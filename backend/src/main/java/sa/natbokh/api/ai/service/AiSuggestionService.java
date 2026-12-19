package sa.natbokh.api.ai.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.config.AiProperties;
import sa.natbokh.api.ai.exception.AiQuotaExceededException;
import sa.natbokh.api.ai.exception.AiRateLimitedException;
import sa.natbokh.api.ai.exception.AiUnavailableException;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.model.AiJob;
import sa.natbokh.api.ai.model.AiRecipe;
import sa.natbokh.api.ai.model.Cuisine;
import sa.natbokh.api.ai.provider.AiProvider;
import sa.natbokh.api.ai.provider.OllamaClient;
import sa.natbokh.api.ai.provider.OpenAiCompatibleProvider;
import sa.natbokh.api.ai.provider.ProviderSlot;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.model.Dish;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;
import sa.natbokh.api.catalog.service.CatalogService;
import sa.natbokh.api.photos.service.DishPhotoLibrary;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.common.text.DishNames;
import sa.natbokh.api.settings.model.AppSettings;
import sa.natbokh.api.settings.model.SettingsChangedEvent;
import sa.natbokh.api.settings.service.SettingsService;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionRequest;
import sa.natbokh.api.suggestion.service.SuggestionRanker;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.stream.Collectors;

/**
 * "اقتراحات ذكية": sends the user's ingredients to every AI provider that still has
 * free quota (Groq, Gemini, local Ollama…) <b>at the same time</b>. Each provider's
 * dishes are added to the job as soon as it answers, so the app can show the fastest
 * answer first and add the others when they arrive.
 *
 * - Providers that hit their free limit (429) are paused and skipped until it resets.
 * - Finished results are cached per (ingredients, meal, mood).
 * - Every AI dish is saved ({@link AiDishRepository}). Saved dishes that fit the user's
 *   ingredients are shown first and, when there are enough, no AI is called at all.
 */
@Service
public class AiSuggestionService {

    private static final Logger log = LoggerFactory.getLogger(AiSuggestionService.class);

    private static final Duration JOB_TTL = Duration.ofMinutes(15);

    static final String SAVED_ID = "saved";
    static final String TRUSTED_LABEL = "مجرَّبة";
    static final String SAVED_LABEL = "محفوظة";

    /** Shown to users instead of any provider's own error (they never see provider names). */
    static final String BUSY_MESSAGE = "المساعد الذكي مشغول دلوقتي، جرّب كمان شوية";
    static final String NOTHING_FOUND = "المساعد مالقاش اقتراحات مناسبة، جرّب تزوّد مكونات";
    static final int MAX_MISSING_SAVED = 2;
    /** Saved dishes must use at least this many of the user's main ingredients to be reused. */
    static final int MIN_MAIN_SAVED = 2;
    /** New AI dishes must use at least this many (the model sometimes ignores the list). */
    static final int MIN_MAIN_AI = 1;

    // Changed by the admin (الإعدادات) without a restart: see apply().
    private volatile List<ProviderSlot> slots;
    private volatile int count;
    private volatile Cuisine cuisine;
    private volatile String systemPrompt;
    private volatile Duration cacheTtl;
    /** Each provider's settings and slot, so unchanged providers keep today's count and pauses. */
    private final Map<String, SlotEntry> slotById = new ConcurrentHashMap<>();

    private final CatalogService catalog;
    private final AiDishRepository store;
    private final DishPhotoLibrary library;
    private final ObjectMapper json;
    private final ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor();
    private final Map<String, AiJob> jobs = new ConcurrentHashMap<>();
    private final Map<String, Cached> cache = new ConcurrentHashMap<>();

    private record Cached(Instant at, AiJob.Snapshot value, List<Menu> menus) {
    }

    private record SlotEntry(AiProperties.Provider config, int maxTokens, ProviderSlot slot) {
    }

    @Autowired
    public AiSuggestionService(SettingsService settings, CatalogService catalog, ObjectMapper json,
                               AiDishRepository store, DishPhotoLibrary library) {
        this.catalog = catalog;
        this.store = store;
        this.json = json;
        this.library = library;
        apply(settings.current());
    }

    AiSuggestionService(List<ProviderSlot> slots, CatalogService catalog, ObjectMapper json, AiDishRepository store,
                        DishPhotoLibrary library, int count, long cacheMinutes, Cuisine cuisine) {
        this.catalog = catalog;
        this.store = store;
        this.json = json;
        this.library = library;
        this.slots = List.copyOf(slots);
        setGeneral(count, cacheMinutes, cuisine);
    }

    /** The admin saved settings: rebuild only what changed. */
    @EventListener
    public void onSettingsChanged(SettingsChangedEvent e) {
        if (!e.after().sameAi(e.before())) {
            apply(e.after());
        }
    }

    synchronized void apply(AppSettings s) {
        Cuisine before = cuisine;
        List<ProviderSlot> out = new ArrayList<>();
        Map<String, SlotEntry> next = new LinkedHashMap<>();
        for (AiProperties.Provider p : s.providers()) {
            if (p.id() == null || p.id().isBlank()) { // turned-off services stay listed (status page)
                continue;
            }
            int maxTokens = p.maxTokens() != null && p.maxTokens() > 0 ? p.maxTokens() : s.maxTokens();
            SlotEntry old = slotById.get(p.id());
            SlotEntry entry = old != null && old.config().equals(p) && old.maxTokens() == maxTokens ? old
                    : new SlotEntry(p, maxTokens, newSlot(p, maxTokens));
            next.put(p.id(), entry);
            out.add(entry.slot());
        }
        slotById.clear();
        slotById.putAll(next);
        slots = List.copyOf(out);
        setGeneral(s.suggestionsCount(), s.cacheMinutes(), Cuisine.of(s.cuisine()));
        if (before != null) {
            cache.clear(); // old answers came from the old services or cuisine
        }
        log.info("AI providers: {}", slots.stream()
                .map(x -> x.provider().id() + "(" + x.provider().model() + ", "
                        + (x.provider().isConfigured() ? "on" : "off") + ")")
                .collect(Collectors.joining(", ")));
    }

    private ProviderSlot newSlot(AiProperties.Provider p, int maxTokens) {
        AiProvider provider = "ollama".equalsIgnoreCase(p.type())
                ? new OllamaClient(p, json)
                : new OpenAiCompatibleProvider(p, json);
        return new ProviderSlot(provider, p.dailyLimit(), p.maxConcurrent(), maxTokens, Clock.systemUTC());
    }

    private void setGeneral(int count, long cacheMinutes, Cuisine cuisine) {
        this.cuisine = cuisine;
        this.systemPrompt = cuisine.systemPrompt();
        this.count = Math.max(1, count);
        this.cacheTtl = Duration.ofMinutes(Math.max(0, cacheMinutes));
    }

    @PreDestroy
    void shutdown() {
        executor.shutdownNow();
    }

    /** For /api/v1/ai/status: which providers would be used right now. */
    public Map<String, Object> status() {
        List<Map<String, Object>> list = new ArrayList<>();
        boolean any = false;
        for (ProviderSlot s : slots) {
            String reason = s.unavailableReason();
            if (reason == null && !s.provider().isReachable()) {
                reason = "مش شغال";
            }
            any |= reason == null;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", s.provider().id());
            m.put("label", s.provider().label());
            m.put("model", s.provider().model());
            m.put("ready", reason == null);
            m.put("usedToday", s.usedToday());
            if (reason != null) {
                m.put("reason", reason);
            }
            list.add(m);
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("available", any);
        out.put("model", list.stream().filter(m -> Boolean.TRUE.equals(m.get("ready")))
                .map(m -> (String) m.get("model")).collect(Collectors.joining(", ")));
        out.put("providers", list);
        return out;
    }

    /**
     * The caller's daily AI allowance. {@link #consume()} is only called when an AI
     * service is really asked; saved and cached answers are free.
     */
    public interface QuotaGate {
        /** Takes one request; returns how many are left today, or throws {@link AiQuotaExceededException}. */
        int consume();

        /** Gives the request back (no AI service could take it). */
        void refund();

        /** Left today, without taking one. */
        int remaining();

        QuotaGate NONE = new QuotaGate() {
            public int consume() {
                return Integer.MAX_VALUE;
            }

            public void refund() {
            }

            public int remaining() {
                return Integer.MAX_VALUE;
            }
        };
    }

    /** Daily allowance shown with a job: left today, and whether this answer hit the limit. */
    record JobQuota(Integer remaining, boolean limitReached) {
    }

    private final Map<String, JobQuota> jobQuota = new ConcurrentHashMap<>();

    /**
     * One suggested full meal.
     *
     * @param number  unique, so "اقتراحات أكتر" never mixes new menus into the ones on screen
     * @param courses normalized dish name → شوربة، طبق رئيسي…, in serving order. A dish such as
     *                أرز أبيض may be in more than one menu.
     * @param mains   its dishes that aren't rice, salad, soup…
     */
    record Menu(int number, Map<String, String> courses, Set<String> mains) {
    }

    /** Full meals per job (no entry for normal suggestions). */
    private final Map<String, List<Menu>> jobMenus = new ConcurrentHashMap<>();

    private final AtomicInteger menuNumbers = new AtomicInteger((int) (System.currentTimeMillis() / 1000 % 1_000_000_000));

    private static final int MENUS_PER_ANSWER = 3;

    /**
     * Groups an AI answer into menus whose dishes go together, and keeps only the dishes used in
     * them. {@code dishes} are the answer's dishes after checks (a rejected dish is missing).
     */
    private List<SuggestionDto> buildMenus(AiJob job, List<AiRecipe.Dish> raw, List<SuggestionDto> dishes) {
        Map<String, SuggestionDto> byName = new LinkedHashMap<>();
        dishes.forEach(d -> byName.putIfAbsent(AiJob.normalize(d.dish().name()), d));
        Map<Integer, Map<String, AiRecipe.Dish>> groups = new LinkedHashMap<>();
        for (AiRecipe.Dish d : raw) {
            if (d != null && d.name() != null && byName.containsKey(AiJob.normalize(d.name()))) {
                groups.computeIfAbsent(d.meal() == null ? 0 : d.meal(), k -> new LinkedHashMap<>())
                        .putIfAbsent(AiJob.normalize(d.name()), d);
            }
        }
        List<Menu> menus = jobMenus.computeIfAbsent(job.id(), k -> new CopyOnWriteArrayList<>());
        Map<String, SuggestionDto> used = new LinkedHashMap<>();
        int added = 0;
        for (Map<String, AiRecipe.Dish> group : groups.values()) {
            List<AiRecipe.Dish> picked = MenuHarmony.pick(List.copyOf(group.values()), AiRecipe.Dish::name);
            if (picked.isEmpty() || added == MENUS_PER_ANSWER) {
                continue;
            }
            Map<String, String> courses = new LinkedHashMap<>();
            Set<String> mains = new HashSet<>();
            for (AiRecipe.Dish d : picked) {
                String name = AiJob.normalize(d.name());
                String course = d.course() == null ? "" : d.course().trim();
                courses.put(name, course.length() > 30 ? course.substring(0, 30) : course);
                if (!MenuHarmony.isSide(d.name())) {
                    mains.add(name);
                }
            }
            synchronized (menus) { // AI services answer at the same time
                if (menus.stream().anyMatch(m -> m.mains().containsAll(mains) || mains.containsAll(m.mains()))) {
                    continue;
                }
                menus.add(new Menu(menuNumbers.incrementAndGet(), courses, mains));
            }
            added++;
            courses.keySet().forEach(n -> used.put(n, byName.get(n)));
        }
        return List.copyOf(used.values());
    }

    /**
     * Starts a job: every provider with free quota gets the request in parallel.
     *
     * @param fresh true to ignore the cache ("اقتراحات تانية")
     */
    public AiJob start(SuggestionRequest request, boolean fresh) {
        return start(request, fresh, List.of(), QuotaGate.NONE);
    }

    /**
     * @param exclude dish names the user already sees ("اقتراحات أكتر"): asked to avoid
     *                and filtered out of the answer
     * @param quota   the caller's daily AI allowance
     */
    public AiJob start(SuggestionRequest request, boolean fresh, List<String> exclude, QuotaGate quota) {
        return start(request, fresh, exclude, quota, false);
    }

    /**
     * @param fullMeals "اقترح منيو كامل": full meals of 2–3 dishes eaten together (e.g. شوربة لسان
     *              عصفور + محشي ورق عنب + لحمة مسلوقة); each dish comes back with its meal number
     *              and course
     */
    public AiJob start(SuggestionRequest request, boolean fresh, List<String> exclude, QuotaGate quota,
                       boolean fullMeals) {
        purgeOldJobs();
        // Full meals are breakfast, lunch or dinner: for appetizers and sweets it's a normal list.
        boolean combo = fullMeals && (request.meal() == null || request.meal().isMainMeal());
        Set<String> have = new TreeSet<>(request.ingredients());
        String key = (combo ? "combo|" : "") + String.join(",", have) + "|" + request.meal() + "|" + request.mood();
        Set<String> excluded = new java.util.HashSet<>();
        // New menus may have rice, salad or soup again, but not the same main dishes.
        List<String> shown = combo ? exclude.stream().filter(n -> !MenuHarmony.isSide(n)).toList() : exclude;
        shown.forEach(n -> excluded.add(AiJob.normalize(n)));
        boolean more = !exclude.isEmpty();
        if (more) {
            fresh = true; // "اقتراحات أكتر" always asks for new dishes
        }

        Cached hit = cache.get(key);
        if (!fresh && hit != null && hit.at().plus(cacheTtl).isAfter(Instant.now())) {
            AiJob job = AiJob.fromCache(UUID.randomUUID().toString(), hit.value());
            if (hit.menus() != null) {
                jobMenus.put(job.id(), hit.menus());
            }
            jobs.put(job.id(), job);
            remember(job, quota.remaining(), false);
            return job;
        }

        AiMapperContext ctx = context();

        // No ingredients picked ("اقترح عليّا على طول"): popular dishes for the meal and mood.
        boolean open = isOpen(have, ctx.mapper().staples());

        // 1) Our own recipes, then dishes saved from earlier AI answers, that fit (skipped for
        // "اقتراحات تانية"). Full meals are always new (saved dishes don't know which meal they
        // belonged to). When enough fit, the AI isn't asked at all.
        List<AiJob.Item> saved = fresh || combo ? List.of()
                : open ? ownFirst(catalogForOpen(request.meal(), request.mood()),
                        savedForOpen(request.meal(), request.mood()))
                : ownFirst(catalogMatches(have, ctx.mapper().staples(), ctx.mapper().spices(), request.meal(),
                                request.mood()),
                        savedMatches(have, ctx.mapper().staples(), ctx.mapper().spices(), request.meal(),
                                request.mood()));
        saved = saved.stream()
                .filter(i -> !excluded.contains(AiJob.normalize(i.suggestion().dish().name())))
                .toList();
        if (saved.size() >= count) {
            AiJob job = new AiJob(UUID.randomUUID().toString(), List.of());
            job.addSaved(saved);
            jobs.put(job.id(), job);
            remember(job, quota.remaining(), false);
            log.info("AI request [{}] answered from {} of our / saved dishes, no AI call", key, saved.size());
            return job;
        }

        // 2) Every provider that still has free quota, in parallel.
        List<ProviderSlot> all = slots;
        List<ProviderSlot> chosen = new ArrayList<>();
        for (ProviderSlot s : all) {
            if (s.tryAcquire()) {
                chosen.add(s);
            }
        }
        if (chosen.isEmpty() && saved.isEmpty()) {
            throw new AiUnavailableException(BUSY_MESSAGE);
        }

        // 3) The phone's daily allowance: only now, because an AI service will really be asked.
        Integer remaining = null;
        if (!chosen.isEmpty()) {
            try {
                remaining = quota.consume();
            } catch (AiQuotaExceededException e) {
                chosen.forEach(ProviderSlot::release);
                if (saved.isEmpty()) {
                    throw e;
                }
                // Over the limit, but saved dishes fit: show those.
                AiJob job = new AiJob(UUID.randomUUID().toString(), List.of());
                job.addSaved(saved);
                jobs.put(job.id(), job);
                remember(job, 0, true);
                return job;
            }
        }

        // Only avoid what this answer already shows. The catalog is NOT excluded any more:
        // telling the model to skip ملوخية or محشي pushed it to strange dishes. A suggestion
        // that is already in the catalog is answered with our own recipe instead (see run()).
        List<String> avoid = new ArrayList<>(shown);
        saved.forEach(i -> avoid.add(i.suggestion().dish().name()));
        String prompt = combo
                ? comboPrompt(have, ctx.mapper().staples(), request.meal(), request.mood(), avoid)
                : open
                ? openPrompt(ctx.mapper().staples(), request.meal(), request.mood(), avoid)
                : userPrompt(have, ctx.mapper().staples(), ctx.mapper().spices(), request.meal(), request.mood(), avoid);
        // Different seed per request so "fresh" results never reuse old dish ids.
        String seed = Long.toString(Math.abs((key + System.nanoTime()).hashCode()), 36);

        AiJob job = new AiJob(UUID.randomUUID().toString(), chosen.stream().map(ProviderSlot::provider).toList());
        job.addSaved(saved);
        job.onDone(snap -> {
            // "اقتراحات أكتر" answers are extras, not the answer for this request.
            if (!snap.results().isEmpty() && !more) {
                cache.put(key, new Cached(Instant.now(), snap, jobMenus.get(job.id())));
            }
        });
        jobs.put(job.id(), job);
        remember(job, remaining, false);

        for (ProviderSlot slot : chosen) {
            int index = all.indexOf(slot);
            executor.submit(() -> run(slot, index, job, ctx, prompt, have, request, seed, key, open, excluded,
                    combo));
        }
        return job;
    }

    private void remember(AiJob job, Integer remaining, boolean limitReached) {
        Integer shown = remaining == null || remaining == Integer.MAX_VALUE ? null : remaining;
        jobQuota.put(job.id(), new JobQuota(shown, limitReached));
    }

    /** What the app sees for a job, with today's AI allowance. */
    public PublicJob publicJob(String id) {
        AiJob.Snapshot s = job(id);
        JobQuota q = jobQuota.getOrDefault(id, new JobQuota(null, false));
        return toPublic(s, q.remaining(), q.limitReached(), jobMenus.get(id));
    }

    /** {@code catalog}: our dishes (and trusted AI ones) by name, to answer with our own recipe. */
    private record AiMapperContext(AiDishMapper mapper, DishNames.Index<DishDto> catalog) {
    }

    private AiMapperContext context() {
        return new AiMapperContext(new AiDishMapper(catalog.listIngredients()),
                DishNames.index(catalog.listDishes()));
    }

    /**
     * Dishes we already have in the catalog come back as our own recipe (curated, with
     * photos); only new dishes are saved as AI dishes.
     */
    private List<SuggestionDto> useCatalogOrSave(AiProvider p, List<SuggestionDto> mapped, AiMapperContext ctx,
                                                 Set<String> have, Set<String> staples, int maxTokens,
                                                 boolean checkEgyptian) {
        List<SuggestionDto> out = new ArrayList<>();
        List<SuggestionDto> fresh = new ArrayList<>();
        List<Integer> freshAt = new ArrayList<>();
        if (checkEgyptian) {
            mapped = withoutForeign(p, mapped, ctx, maxTokens);
        }
        for (SuggestionDto s : mapped) {
            // Same name, spelled differently, or ours "with something" (ملوخية بالفراخ = ملوخية).
            DishDto ours = ctx.catalog().find(s.dish().name());
            if (ours != null) {
                out.add(rematch(ours, have, staples));
            } else {
                freshAt.add(out.size());
                out.add(null);
                fresh.add(s);
            }
        }
        List<SuggestionDto> saved = persist(p, fresh, have, staples);
        // persist() may drop rejected dishes: fill the slots in order, then remove empty ones.
        for (int i = 0; i < freshAt.size(); i++) {
            out.set(freshAt.get(i), i < saved.size() ? saved.get(i) : null);
        }
        return out.stream().filter(java.util.Objects::nonNull).toList();
    }

    /**
     * The usual English names of Arabic dish names (to search photos of dishes saved before the
     * AI was asked for them). Uses the first AI service that is free right now; one request.
     * Names it couldn't translate are missing from the answer; empty when no service answered.
     */
    public Map<String, String> englishNames(List<String> names) {
        if (names.isEmpty()) {
            return Map.of();
        }
        Map<String, Object> pair = Map.of("type", "object",
                "properties", Map.of("ar", Map.of("type", "string"), "en", Map.of("type", "string")),
                "required", List.of("ar", "en"));
        Map<String, Object> schema = Map.of("type", "object",
                "properties", Map.of("names", Map.of("type", "array", "items", pair)),
                "required", List.of("names"));
        String system = """
                You translate Arab home-cooking dish names into the common English name people use \
                for that dish (e.g. كشري -> Koshari, محشي ورق عنب -> Stuffed grape leaves, \
                ملوخية بالفراخ -> Molokhia with chicken). Answer JSON only: {"names":[{"ar":…,"en":…}]}, \
                "ar" copied exactly from the list.""";
        String user = String.join("\n", names);
        for (ProviderSlot slot : slots) {
            if (!slot.tryAcquire()) {
                continue;
            }
            try {
                String text = slot.provider().chatJson(system, user, schema, 0.2, Math.min(slot.maxTokens(), 1500));
                Map<String, String> out = new LinkedHashMap<>();
                for (com.fasterxml.jackson.databind.JsonNode n : json.readTree(AiProvider.cleanJson(text)).path("names")) {
                    String en = AiDishMapper.englishName(n.path("en").asText(null));
                    String ar = n.path("ar").asText("").strip();
                    if (en != null && names.contains(ar)) {
                        out.put(ar, en);
                    }
                }
                log.info("AI {} gave English names for {} of {} dishes", slot.provider().id(), out.size(), names.size());
                return out;
            } catch (AiRateLimitedException e) {
                slot.pause(e.retryAfter());
            } catch (Exception e) {
                log.warn("AI {} couldn't translate dish names: {}", slot.provider().id(), e.toString());
            } finally {
                slot.release();
            }
        }
        return Map.of();
    }

    private void run(ProviderSlot slot, int index, AiJob job, AiMapperContext ctx, String prompt, Set<String> have,
                     SuggestionRequest request, String seed, String key, boolean open, Set<String> excluded,
                     boolean combo) {
        AiProvider p = slot.provider();
        long started = System.currentTimeMillis();
        try {
            String answer = combo
                    // A full-meal answer has 2–3 times more dishes: allow more tokens.
                    ? p.chatJson(systemPrompt, prompt, AiRecipe.comboSchema(), 0.7, Math.min(slot.maxTokens() * 2, 8000))
                    : p.chatJson(systemPrompt, prompt, AiRecipe.schema(), 0.7, slot.maxTokens());
            long ms = System.currentTimeMillis() - started;
            List<AiRecipe.Dish> raw = parse(p, answer);
            List<SuggestionDto> mapped = ctx.mapper().toSuggestions(
                    // Ids must not reveal the provider: use its position, not its name.
                    raw, new HashSet<>(have), request.mood(), request.meal(),
                    seed + "p" + index);
            Set<String> staples = ctx.mapper().staples();
            Set<String> spices = ctx.mapper().spices();
            int required = SuggestionRanker.requiredMain(have, staples, spices, MIN_MAIN_AI);
            List<SuggestionDto> list = useCatalogOrSave(p, mapped, ctx, have, staples, slot.maxTokens(), true).stream()
                    // Already on the user's screen ("اقتراحات أكتر").
                    .filter(s -> !excluded.contains(AiJob.normalize(s.dish().name())))
                    // غدا / عشا: a soup or salad on its own is not the meal (full menus keep
                    // them as the meal's sides).
                    .filter(s -> combo || MenuHarmony.fitsMeal(s.dish().name(), request.meal()))
                    // Open mode: the user picked nothing, so everything is "missing" by design.
                    // Full meals: the user's ingredients are only a hint.
                    .filter(s -> open || combo || s.missing().size() <= 3)
                    // The model sometimes suggests dishes that ignore what the user has.
                    .filter(s -> open || combo
                            || SuggestionRanker.isRelevant(coverage(s, have, staples, spices), required))
                    // Full meals keep the model's order (see buildMenus).
                    .sorted(combo ? (a, b) -> 0 : Comparator
                            .comparing((SuggestionDto s) -> coverage(s, have, staples, spices).score(),
                                    Comparator.reverseOrder())
                            // Real, well-known dishes of this meal first, unusual ones last.
                            .thenComparingInt(s -> cuisine.famousRank(s.dish().name(), request.meal()))
                            .thenComparing(s -> !fitsMood(s.dish(), request.mood()))
                            .thenComparingInt(s -> s.missing().size()))
                    .limit(combo ? Long.MAX_VALUE : count)
                    .toList();
            if (combo) {
                list = buildMenus(job, raw, list);
            }
            log.info("AI {} answered in {} ms with {} dishes", p.id(), ms, list.size());
            job.succeeded(p, ms, list);
        } catch (AiRateLimitedException e) {
            slot.pause(e.retryAfter());
            job.failed(p, System.currentTimeMillis() - started, e.getMessage());
        } catch (AiUnavailableException e) {
            job.failed(p, System.currentTimeMillis() - started, e.getMessage());
        } catch (RuntimeException e) {
            log.warn("AI {} failed", p.id(), e);
            job.failed(p, System.currentTimeMillis() - started, p.label() + ": حصلت مشكلة");
        } finally {
            slot.release();
        }
    }

    /** Latest state of a job: finished providers, dishes so far, and whether it's done. */
    public AiJob.Snapshot job(String id) {
        AiJob job = jobs.get(id);
        if (job == null) {
            throw new NotFoundException("الطلب ده انتهى، ابدأ من جديد");
        }
        return job.snapshot();
    }

    /** What the app sees: no provider names, models or provider errors. */
    /**
     * @param meal   full meals only: dishes with the same number are one meal
     * @param course full meals only: شوربة، طبق رئيسي، طبق جانبي…
     */
    public record PublicItem(String source, SuggestionDto suggestion, Integer meal, String course) {
    }

    /**
     * @param remaining    AI requests left today for this phone (null = not counted)
     * @param limitReached this answer was cut short by the daily limit
     */
    public record PublicJob(String id, boolean done, int pending, List<PublicItem> results, String error,
                            Integer remaining, boolean limitReached) {
    }

    /**
     * Hides which AI services we use. {@code source}: "ai" (new), "saved" (from an earlier
     * answer) or "trusted" (cooked and liked by users). {@code error} is a generic message,
     * only when everything finished without a single dish.
     */
    public static PublicJob toPublic(AiJob.Snapshot s) {
        return toPublic(s, null, false);
    }

    public static PublicJob toPublic(AiJob.Snapshot s, Integer remaining, boolean limitReached) {
        return toPublic(s, remaining, limitReached, null);
    }

    static PublicJob toPublic(AiJob.Snapshot s, Integer remaining, boolean limitReached,
                              List<Menu> menus) {
        int pending = (int) s.providers().stream().filter(p -> p.status() == AiJob.Status.PENDING).count();
        List<PublicItem> items = new ArrayList<>();
        if (menus == null) {
            s.results().forEach(i -> items.add(publicItem(i, null, null)));
        } else {
            Map<String, AiJob.Item> byName = new java.util.HashMap<>();
            s.results().forEach(i -> byName.put(AiJob.normalize(i.suggestion().dish().name()), i));
            for (Menu menu : menus) {
                // Its dishes are added a moment after the menu: show it only when it's whole.
                if (byName.keySet().containsAll(menu.courses().keySet())) {
                    menu.courses().forEach((name, course) -> items.add(
                            publicItem(byName.get(name), menu.number(), course.isEmpty() ? null : course)));
                }
            }
        }
        String error = null;
        if (s.done() && items.isEmpty()) {
            boolean allBusy = s.providers().stream()
                    .allMatch(p -> p.message() == null || !p.message().contains("مفيش اقتراحات"));
            error = allBusy ? BUSY_MESSAGE : NOTHING_FOUND;
        }
        return new PublicJob(s.id(), s.done(), pending, items, error, remaining, limitReached);
    }

    private static PublicItem publicItem(AiJob.Item i, Integer meal, String course) {
        return new PublicItem(
                !SAVED_ID.equals(i.provider()) ? "ai" : TRUSTED_LABEL.equals(i.label()) ? "trusted" : "saved",
                i.suggestion(), meal, course);
    }

    /** Public status: only whether AI suggestions work right now. */
    public Map<String, Object> publicStatus() {
        return Map.of("available", Boolean.TRUE.equals(status().get("available")));
    }

    /** Old one-shot API: waits for all providers and returns every dish. */
    public List<SuggestionDto> suggest(SuggestionRequest request) {
        AiJob job = start(request, false);
        try {
            AiJob.Snapshot snap = job.await(Duration.ofMinutes(5).toMillis());
            if (snap.results().isEmpty()) {
                throw new AiUnavailableException(toPublic(snap).error() != null ? toPublic(snap).error() : BUSY_MESSAGE);
            }
            return snap.results().stream().map(AiJob.Item::suggestion).toList();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AiUnavailableException("الطلب اتلغى");
        }
    }

    /**
     * Saves each dish. A dish with a name we already have comes back as the saved one (same id
     * for everyone, so feedback adds up); dishes the admin or users rejected are dropped.
     * A database problem never breaks the user's request.
     */
    private List<SuggestionDto> persist(AiProvider p, List<SuggestionDto> mapped, Set<String> have,
                                        Set<String> staples) {
        List<SuggestionDto> out = new ArrayList<>();
        for (SuggestionDto raw : mapped) {
            // Our own photo of this dish, when the library has one.
            SuggestionDto s = new SuggestionDto(library.withPhoto(raw.dish()), raw.missing(), raw.percent());
            try {
                AiDishRepository.StoredDish stored = store.save(p.id(), cuisine.name(), s.dish());
                if (!stored.status().reusable()) {
                    continue;
                }
                out.add(stored.id().equals(s.dish().id()) ? s : rematch(stored.dish(), have, staples));
            } catch (RuntimeException e) {
                log.warn("Could not save AI dish {}: {}", s.dish().name(), e.toString());
                out.add(s);
            }
        }
        return out;
    }

    /**
     * Saved AI dishes shown again without asking the AI: ones users cooked and liked
     * (TRUSTED), or famous dishes of this meal. Unusual names saved earlier are not
     * reused, so they stop coming back.
     */
    private boolean reusable(AiDishRepository.StoredDish d, Meal meal) {
        return d.status() == AiDishStatus.TRUSTED || cuisine.famousRank(d.dish().name(), meal) == 0;
    }

    /** Saved AI dishes worth reusing, without the ones we now have as our own recipe. */
    private List<AiDishRepository.StoredDish> reusable(List<AiDishRepository.StoredDish> stored, Meal meal) {
        DishNames.Index<DishDto> ours = DishNames.index(ownDishes());
        return stored.stream()
                .filter(d -> !ours.has(d.dish().name()))
                .filter(d -> MenuHarmony.fitsMeal(d.dish().name(), meal))
                .filter(d -> reusable(d, meal))
                .toList();
    }

    /** Fast mood: 30 minutes or less (a little slack). Family: serves 4+. */
    static boolean fitsMood(DishDto dish, Mood mood) {
        if (mood == null) {
            return true;
        }
        return switch (mood) {
            case FAST -> dish.minutes() <= 35;
            case FAMILY -> dish.baseServings() >= 4;
            default -> true;
        };
    }

    /** True when the user picked no real ingredient (only basics or nothing). */
    static boolean isOpen(Set<String> have, Set<String> staples) {
        return have.stream().allMatch(staples::contains);
    }

    /**
     * Open mode: saved dishes for the meal, mood matches and TRUSTED ones first, the rest
     * shuffled so the same button gives some variety.
     */
    private List<AiJob.Item> savedForOpen(Meal meal, Mood mood) {
        List<AiDishRepository.StoredDish> stored;
        try {
            stored = new ArrayList<>(reusable(store.findReusable(meal, cuisine.name(), 300), meal));
        } catch (RuntimeException e) {
            log.warn("Could not read saved AI dishes: {}", e.toString());
            return List.of();
        }
        java.util.Collections.shuffle(stored);
        stored.sort(Comparator
                .comparing((AiDishRepository.StoredDish d) -> !(mood != null && d.dish().moods() != null
                        && d.dish().moods().contains(mood)))
                .thenComparingInt(d -> cuisine.famousRank(d.dish().name(), meal))
                .thenComparing(d -> d.status() != AiDishStatus.TRUSTED));
        return stored.stream()
                .limit(count)
                .map(d -> new AiJob.Item(SAVED_ID,
                        d.status() == AiDishStatus.TRUSTED ? TRUSTED_LABEL : SAVED_LABEL,
                        rematch(d.dish(), Set.of(), Set.of())))
                .toList();
    }

    /** Our recipes first, then saved AI dishes with other names, at most {@code count}. */
    private List<AiJob.Item> ownFirst(List<AiJob.Item> ours, List<AiJob.Item> saved) {
        Set<String> names = new java.util.HashSet<>();
        List<AiJob.Item> out = new ArrayList<>();
        for (List<AiJob.Item> list : List.of(ours, saved)) {
            for (AiJob.Item i : list) {
                if (out.size() < count && names.add(AiJob.normalize(i.suggestion().dish().name()))) {
                    out.add(i);
                }
            }
        }
        return out;
    }

    /**
     * Our own recipes that fit what the user has, by the same rules as saved AI dishes.
     * Shown as "مجرَّبة" (they're our tested recipes).
     */
    private List<AiJob.Item> catalogMatches(Set<String> have, Set<String> staples, Set<String> spices,
                                            Meal meal, Mood mood) {
        List<DishDto> own = ownDishes().stream().filter(d -> MenuHarmony.fitsMeal(d.name(), meal)).toList();
        Map<String, DishDto> byId = new LinkedHashMap<>();
        own.forEach(d -> byId.put(d.id(), d));
        List<SuggestionRanker.Candidate> candidates = own.stream()
                .map(d -> new SuggestionRanker.Candidate(d.id(),
                        d.ingredients().stream().map(DishIngredientDto::name).toList(),
                        d.moods() == null ? Set.of() : d.moods(),
                        d.meals() == null ? Set.of() : d.meals(),
                        d.minutes()))
                .toList();
        return SuggestionRanker.rank(candidates, have, staples, spices, mood, meal, MAX_MISSING_SAVED,
                        MIN_MAIN_SAVED).stream()
                .limit(count)
                .map(r -> new AiJob.Item(SAVED_ID, TRUSTED_LABEL,
                        new SuggestionDto(byId.get(r.id()), r.missing(), r.percent())))
                .toList();
    }

    /** No ingredients picked: our recipes for the meal and mood, in a different order each time. */
    private List<AiJob.Item> catalogForOpen(Meal meal, Mood mood) {
        List<DishDto> own = new ArrayList<>(ownDishes().stream()
                .filter(d -> meal == null || d.meals() == null || d.meals().isEmpty() || d.meals().contains(meal))
                .filter(d -> MenuHarmony.fitsMeal(d.name(), meal))
                .filter(d -> fitsMood(d, mood))
                .toList());
        java.util.Collections.shuffle(own);
        own.sort(Comparator.comparing((DishDto d) -> !(mood != null && d.moods() != null && d.moods().contains(mood))));
        return own.stream()
                .limit(count)
                .map(d -> new AiJob.Item(SAVED_ID, TRUSTED_LABEL, rematch(d, Set.of(), Set.of())))
                .toList();
    }

    private List<DishDto> ownDishes() {
        try {
            return catalog.ownDishes();
        } catch (RuntimeException e) {
            log.warn("Could not read our dishes: {}", e.toString());
            return List.of();
        }
    }

    /** Saved dishes that fit what the user has (same rules as the normal suggestions). */
    private List<AiJob.Item> savedMatches(Set<String> have, Set<String> staples, Set<String> spices,
                                          Meal meal, Mood mood) {
        List<AiDishRepository.StoredDish> stored;
        try {
            // Only dishes of the current cuisine are reused.
            stored = store.findReusable(meal, cuisine.name(), 300);
        } catch (RuntimeException e) {
            log.warn("Could not read saved AI dishes: {}", e.toString());
            return List.of();
        }
        stored = reusable(stored, meal);
        Map<String, AiDishRepository.StoredDish> byId = new LinkedHashMap<>();
        stored.forEach(d -> byId.put(d.id(), d));
        List<SuggestionRanker.Candidate> candidates = stored.stream()
                .map(d -> new SuggestionRanker.Candidate(d.id(),
                        d.dish().ingredients().stream().map(DishIngredientDto::name).toList(),
                        d.dish().moods() == null ? Set.of() : d.dish().moods(),
                        d.dish().meals() == null ? Set.of() : d.dish().meals(),
                        d.dish().minutes()))
                .toList();
        // Only dishes that really use what the user picked (e.g. not بطاطس محمرة for مكرونة + عدس).
        return SuggestionRanker.rank(candidates, have, staples, spices, mood, meal, MAX_MISSING_SAVED,
                        MIN_MAIN_SAVED).stream()
                .limit(count)
                .map(r -> {
                    AiDishRepository.StoredDish d = byId.get(r.id());
                    String label = d.status() == AiDishStatus.TRUSTED ? TRUSTED_LABEL : SAVED_LABEL;
                    return new AiJob.Item(SAVED_ID, label, new SuggestionDto(d.dish(), r.missing(), r.percent()));
                })
                .toList();
    }

    static SuggestionRanker.Coverage coverage(SuggestionDto s, Set<String> have, Set<String> staples,
                                              Set<String> spices) {
        return SuggestionRanker.coverage(
                s.dish().ingredients().stream().map(DishIngredientDto::name).toList(), have, staples, spices);
    }

    static SuggestionDto rematch(DishDto dish, Set<String> have, Set<String> staples) {
        List<String> missing = dish.ingredients().stream()
                .map(DishIngredientDto::name)
                .filter(n -> !have.contains(n) && !staples.contains(n))
                .toList();
        int total = dish.ingredients().size();
        int percent = total == 0 ? 100 : (int) Math.round((total - missing.size()) * 100.0 / total);
        return new SuggestionDto(dish, missing, percent);
    }

    // ---- Egyptian check ----

    /**
     * Drops dishes the AI made up from another kitchen ("باستا ألفريدو"). Only names we don't
     * know are checked: famous ones, ours, and names saved before (whatever their status) pass
     * at once, so each new name is checked once. A dish that fails is saved as REJECTED with
     * "not Egyptian", so the admin sees it and can bring it back. When the check can't run,
     * nothing is dropped.
     */
    private List<SuggestionDto> withoutForeign(AiProvider p, List<SuggestionDto> mapped, AiMapperContext ctx,
                                               int maxTokens) {
        Map<String, SuggestionDto> unknown = new LinkedHashMap<>();
        for (SuggestionDto s : mapped) {
            String name = s.dish().name();
            if (cuisine.famousRank(name, null) < 2 || ctx.catalog().has(name)) {
                continue;
            }
            unknown.putIfAbsent(AiJob.normalize(name), s);
        }
        if (unknown.isEmpty()) {
            return mapped;
        }
        try {
            unknown.keySet().removeAll(store.savedNameKeys(unknown.keySet()));
        } catch (RuntimeException e) {
            log.warn("Could not read saved AI dish names: {}", e.toString());
            return mapped;
        }
        if (unknown.isEmpty()) {
            return mapped;
        }
        Set<String> foreign = notEgyptian(p, unknown.values().stream().map(s -> s.dish().name()).toList(),
                maxTokens);
        if (foreign.isEmpty()) {
            return mapped;
        }
        List<SuggestionDto> kept = new ArrayList<>();
        for (SuggestionDto s : mapped) {
            if (!foreign.contains(s.dish().name())) {
                kept.add(s);
                continue;
            }
            try {
                AiDishRepository.StoredDish stored = store.save(p.id(), cuisine.name(), s.dish());
                store.markNotEgyptian(stored.id());
            } catch (RuntimeException e) {
                log.warn("Could not save AI dish {}: {}", s.dish().name(), e.toString());
            }
        }
        log.info("AI {}: dropped {} dishes that aren't {} home dishes: {}", p.id(), foreign.size(),
                cuisine.name(), foreign);
        return kept;
    }

    /** The names (as given) that the AI says aren't home dishes of our cuisine; empty when unsure. */
    Set<String> notEgyptian(AiProvider p, List<String> names, int maxTokens) {
        Map<String, Object> item = Map.of("type", "object",
                "properties", Map.of("name", Map.of("type", "string"), "home", Map.of("type", "boolean")),
                "required", List.of("name", "home"));
        Map<String, Object> schema = Map.of("type", "object",
                "properties", Map.of("dishes", Map.of("type", "array", "items", item)),
                "required", List.of("dishes"));
        String system = "You check dish names for a home-cooking app for " + cuisine.country + ". "
                + "\"home\" is true when families in " + cuisine.country + " commonly cook this dish at home: "
                + cuisine.country + "'s own dishes, and dishes from elsewhere that are everyday home food "
                + "there (e.g. مكرونة بالبشاميل, شاورما فراخ, بانيه). It is false for dishes of other "
                + "kitchens that are rarely cooked in homes there (e.g. سوشي, باستا ألفريدو, تاكو). "
                + "When unsure, answer true. Answer JSON only: {\"dishes\":[{\"name\":…,\"home\":…}]}, "
                + "\"name\" copied exactly from the list.";
        try {
            String text = p.chatJson(system, String.join("\n", names), schema, 0.0, Math.min(maxTokens, 800));
            Set<String> out = new HashSet<>();
            for (com.fasterxml.jackson.databind.JsonNode n : json.readTree(AiProvider.cleanJson(text)).path("dishes")) {
                String name = n.path("name").asText("").strip();
                if (n.path("home").isBoolean() && !n.path("home").asBoolean() && names.contains(name)) {
                    out.add(name);
                }
            }
            return out;
        } catch (Exception e) {
            // Rate limit, bad JSON, timeout: keep the dishes.
            log.info("AI {}: Egyptian check skipped ({})", p.id(), e.toString());
            return Set.of();
        }
    }

    // ---- A dish by name ----

    /**
     * A recipe for a dish the user searched for: ours or a saved one when we have it (no AI
     * call), else one AI service writes it. Uses one of the phone's daily AI requests.
     */
    public AiJob startNamed(String name, Meal meal, QuotaGate quota) {
        purgeOldJobs();
        String clean = name.strip().replaceAll("\\s+", " ");
        AiMapperContext ctx = context();
        DishDto ours = ctx.catalog().find(clean);
        if (ours != null) {
            return savedJob(new AiJob.Item(SAVED_ID, TRUSTED_LABEL, rematch(ours, Set.of(), Set.of())), quota);
        }
        try {
            var saved = store.findByNameKey(AiJob.normalize(clean)).filter(d -> d.status().reusable());
            if (saved.isPresent()) {
                AiDishRepository.StoredDish d = saved.get();
                return savedJob(new AiJob.Item(SAVED_ID,
                        d.status() == AiDishStatus.TRUSTED ? TRUSTED_LABEL : SAVED_LABEL,
                        rematch(d.dish(), Set.of(), Set.of())), quota);
            }
        } catch (RuntimeException e) {
            log.warn("Could not read saved AI dishes: {}", e.toString());
        }

        String key = "named|" + DishNames.key(clean) + "|" + meal;
        Cached hit = cache.get(key);
        if (hit != null && hit.at().plus(cacheTtl).isAfter(Instant.now())) {
            AiJob job = AiJob.fromCache(UUID.randomUUID().toString(), hit.value());
            jobs.put(job.id(), job);
            remember(job, quota.remaining(), false);
            return job;
        }

        ProviderSlot slot = slots.stream().filter(ProviderSlot::tryAcquire).findFirst()
                .orElseThrow(() -> new AiUnavailableException(BUSY_MESSAGE));
        Integer remaining;
        try {
            remaining = quota.consume();
        } catch (RuntimeException e) {
            slot.release();
            throw e;
        }
        AiJob job = new AiJob(UUID.randomUUID().toString(), List.of(slot.provider()));
        job.onDone(snap -> {
            if (!snap.results().isEmpty()) {
                cache.put(key, new Cached(Instant.now(), snap, null));
            }
        });
        jobs.put(job.id(), job);
        remember(job, remaining, false);
        String prompt = namedPrompt(clean, meal, ctx.mapper().staples());
        String seed = Long.toString(Math.abs((key + System.nanoTime()).hashCode()), 36);
        executor.submit(() -> runNamed(slot, job, ctx, prompt, meal, seed, quota));
        return job;
    }

    private AiJob savedJob(AiJob.Item item, QuotaGate quota) {
        AiJob job = new AiJob(UUID.randomUUID().toString(), List.of());
        job.addSaved(List.of(item));
        jobs.put(job.id(), job);
        remember(job, quota.remaining(), false);
        return job;
    }

    private void runNamed(ProviderSlot slot, AiJob job, AiMapperContext ctx, String prompt, Meal meal, String seed,
                          QuotaGate quota) {
        AiProvider p = slot.provider();
        long started = System.currentTimeMillis();
        try {
            String answer = p.chatJson(systemPrompt, prompt, AiRecipe.schema(), 0.4, slot.maxTokens());
            List<AiRecipe.Dish> raw = parse(p, answer);
            List<SuggestionDto> mapped = ctx.mapper().toSuggestions(raw.stream().limit(1).toList(), new HashSet<>(),
                    null, meal, seed + "n");
            // The user asked for this dish by name: no Egyptian check.
            List<SuggestionDto> list = useCatalogOrSave(p, mapped, ctx, Set.of(), ctx.mapper().staples(),
                    slot.maxTokens(), false);
            if (list.isEmpty()) {
                quota.refund(); // not a dish: don't count it
            }
            job.succeeded(p, System.currentTimeMillis() - started, list);
        } catch (AiRateLimitedException e) {
            slot.pause(e.retryAfter());
            quota.refund();
            job.failed(p, System.currentTimeMillis() - started, e.getMessage());
        } catch (AiUnavailableException e) {
            quota.refund();
            job.failed(p, System.currentTimeMillis() - started, e.getMessage());
        } catch (RuntimeException e) {
            log.warn("AI {} failed", p.id(), e);
            quota.refund();
            job.failed(p, System.currentTimeMillis() - started, p.label() + ": حصلت مشكلة");
        } finally {
            slot.release();
        }
    }

    String namedPrompt(String name, Meal meal, Set<String> staples) {
        StringBuilder p = new StringBuilder();
        p.append("عايز وصفة أكلة اسمها «").append(name).append("».\n");
        if (meal != null) {
            p.append("كنت بدوّر على ").append(mealWord(meal)).append(".\n");
        }
        p.append("اكتبها زي ما بتتعمل في البيوت ال").append(cuisine.adjective.replace("أكلات ", ""))
                .append(". لو الاسم مكتوب غلط شوية، صحّحه للاسم المعروف. ")
                .append("لو ده مش اسم أكلة أصلًا، رجّع قايمة أكلات فاضية.\n");
        p.append("الأساسيات موجودة دايمًا: ").append(String.join("، ", staples)).append(".\n");
        p.append("أكلة واحدة بس: اسم، وصف قصير، الوقت الكلي بالدقايق، المستوى، عدد الأفراد، ")
                .append("المكونات بالكميات، والخطوات (من ٣ لـ ٦ خطوات، كل خطوة جملة قصيرة).");
        return p.toString();
    }

    private static String mealWord(Meal meal) {
        return switch (meal) {
            case BREAKFAST -> "فطار";
            case LUNCH -> "غدا";
            case DINNER -> "عشا";
            case APPETIZER -> "مقبلات";
            case DESSERT -> "حلو";
        };
    }

    private void purgeOldJobs() {
        Instant cutoff = Instant.now().minus(JOB_TTL);
        jobs.values().removeIf(j -> j.createdAt().isBefore(cutoff));
        jobQuota.keySet().retainAll(jobs.keySet());
        jobMenus.keySet().retainAll(jobs.keySet());
    }

    /** Meal and mood come first, as instructions (not just labels). */
    private void appendMealAndMood(StringBuilder p, Meal meal, Mood mood) {
        if (meal != null) {
            p.append(cuisine.mealGuide(meal)).append("\n");
        }
        if (mood != null) {
            p.append(Cuisine.moodGuide(mood)).append("\n");
        }
        if (meal != null || mood != null) {
            p.append("كل الأكلات لازم تناسب ")
                    .append(meal != null ? "الوجبة" : "")
                    .append(meal != null && mood != null ? " و" : "")
                    .append(mood != null ? "المود" : "")
                    .append(" دول.\n");
        }
    }

    String userPrompt(Set<String> have, Set<String> staples, Set<String> spices, Meal meal, Mood mood,
                      List<String> existing) {
        StringBuilder p = new StringBuilder();
        appendMealAndMood(p, meal, mood);
        p.append("المكونات اللي عندي: ").append(String.join("، ", have)).append(".\n");
        p.append("الأساسيات موجودة دايمًا: ").append(String.join("، ", staples)).append(".\n");
        p.append("اقترح ").append(count).append(" أكلات ").append(cuisine.adjective)
                .append(" مختلفة عن بعض بالظبط.\n");
        p.append("كل أكلة لازم تعتمد أساسًا على المكونات اللي عندي، ومسموح بمكونين زيادة بالكتير.\n");
        List<String> main = have.stream().filter(i -> !staples.contains(i) && !spices.contains(i)).toList();
        if (main.size() >= 2) {
            p.append("المكونات الأساسية: ").append(String.join("، ", main))
                    .append(". كل أكلة لازم تستخدم على الأقل اتنين منهم، ")
                    .append("ومتقترحش أكلة بتعتمد على مكون مش في القايمة.\n");
        }
        p.append("اختار من الأكلات ").append(cuisine.adjective).append(" المشهورة دي الأول لو مكوناتها مناسبة: ")
                .append(String.join("، ", cuisine.famousFor(meal))).append(".\n");
        p.append("رتّب الأكلات من الأنسب للأقل: الأولى هي الأكلة ").append(cuisine.adjective)
                .append(" المشهورة اللي بتستخدم أكبر عدد من المكونات دي ")
                .append("(مثلًا: مكرونة + عدس + طماطم ← كشري، مكرونة + طماطم ← مكرونة بالصلصة).\n");
        if (!existing.isEmpty()) {
            p.append("متقترحش الأكلات دي لأنها ظاهرة للمستخدم بالفعل: ")
                    .append(String.join("، ", existing))
                    .append(".\n");
        }
        p.append("لكل أكلة: اسم، وصف قصير، الوقت الكلي بالدقايق، المستوى، عدد الأفراد، ")
                .append("المكونات بالكميات، والخطوات (من ٣ لـ ٥ خطوات، كل خطوة جملة قصيرة).");
        return p.toString();
    }

    /** "اقترح منيو كامل": full meals of 2–3 dishes that are eaten together. */
    String comboPrompt(Set<String> have, Set<String> staples, Meal meal, Mood mood, List<String> existing) {
        StringBuilder p = new StringBuilder();
        appendMealAndMood(p, meal, mood);
        p.append("اقترح ٣ منيوهات (وجبات كاملة) ").append(cuisine.adjective)
                .append(" مختلفة عن بعض. كل منيو فيه من ٢ لـ ٣ أكلات بتتاكل مع بعض على نفس السفرة")
                .append(" زي ما الناس بتعمل في البيت.\n");
        p.append(meal == Meal.BREAKFAST
                ? "أمثلة: فول مدمس + طعمية + بيض بالبسطرمة، أو جبنة قريش بالطماطم + بيض مسلوق + فول بالزيت الحار.\n"
                : meal == Meal.DINNER
                ? "أمثلة: فول + طعمية + سلطة بلدي، أو شوربة عدس + كبدة إسكندراني، أو حواوشي + سلطة طحينة.\n"
                : "أمثلة: شوربة لسان عصفور + محشي ورق عنب + لحمة مسلوقة، أو ملوخية + رز أبيض + فراخ محمرة، "
                        + "أو بامية باللحمة + رز بالشعرية + سلطة خضرا.\n");
        p.append("أهم حاجة إن أكلات كل منيو تليق على بعض: طبق رئيسي واحد بس ")
                .append("ومعاه اللي بيتاكل معاه فعلًا (رز أو عيش، وسلطة أو شوربة)، ")
                .append("أو أكلات فطار متنوعة (زي فول وطعمية وبيض).\n")
                .append("ممنوع في نفس المنيو: نوعين رز أو مكرونة، أو طبيخين (زي ملوخية وبامية)، ")
                .append("أو سمك مع لحمة أو فراخ أو طبيخ، أو أكل فطار مع أكل غدا.\n")
                .append("ينفع نفس الرز أو السلطة تتكرر في منيو تاني: اكتبها تاني مع رقم المنيو بتاعها.\n");
        p.append("الأكلات تكون من الأكلات المشهورة دي أو زيها: ")
                .append(String.join("، ", cuisine.famousFor(meal))).append(".\n");
        p.append("لكل أكلة اكتب meal = رقم المنيو (1 أو 2 أو 3)، و course = نوعها في الوجبة ")
                .append("(شوربة، طبق رئيسي، طبق جانبي، نشويات، سلطة، أو حلو). رتّب أكلات كل منيو ورا بعض.\n");
        List<String> main = have.stream().filter(i -> !staples.contains(i)).toList();
        if (!main.isEmpty()) {
            p.append("عندي المكونات دي، استخدمها لو تنفع: ").append(String.join("، ", main)).append(".\n");
        }
        p.append("الأساسيات موجودة دايمًا: ").append(String.join("، ", staples)).append(".\n");
        if (!existing.isEmpty()) {
            p.append("متقترحش الأكلات دي لأنها ظاهرة للمستخدم بالفعل: ")
                    .append(String.join("، ", existing)).append(".\n");
        }
        p.append("لكل أكلة: اسم، وصف قصير، الوقت الكلي بالدقايق، المستوى، عدد الأفراد، ")
                .append("المكونات بالكميات، والخطوات (من ٣ لـ ٥ خطوات قصيرة).");
        return p.toString();
    }

    /** "اقترح عليّا على طول": no ingredients, just the meal and the mood. */
    String openPrompt(Set<String> staples, Meal meal, Mood mood, List<String> existing) {
        StringBuilder p = new StringBuilder();
        appendMealAndMood(p, meal, mood);
        p.append("معنديش مكونات معينة، اقترح عليّا انت.\n");
        p.append("اقترح ").append(count).append(" أكلات ").append(cuisine.adjective)
                .append(" مشهورة ومحبوبة، مختلفة عن بعض بالظبط، ومكوناتها سهل تتلاقي في أي سوبر ماركت.\n");
        p.append("اختارهم من القايمة دي: ").append(String.join("، ", cuisine.famousFor(meal)))
                .append(". ولو حبيت تقترح أكلة من برّه القايمة، لازم تكون أكلة بيت ").append(cuisine.adjective)
                .append(" معروفة لأي حد في ").append(cuisine.country).append(".\n");
        p.append(meal == Meal.APPETIZER
                        ? "نوّع بينهم (مثلًا: شوربة، سلطة، مخلل، حاجة بالطحينة أو الزبادي)، "
                        : meal == Meal.DESSERT
                        ? "نوّع بينهم (مثلًا: حاجة باللبن، حاجة في الفرن، حاجة سريعة من غير فرن)، "
                        : meal == null || meal == Meal.LUNCH
                        ? "نوّع بينهم (مثلًا: أكلة فيها لحمة أو فراخ، أكلة نباتية، أكلة بالرز أو المكرونة)، "
                        : "نوّع بينهم (مثلًا: فول، بيض، جبن، حاجة سخنة وحاجة ساقعة)، ")
                .append("ورتّبهم من الأنسب للوجبة والمود للأقل.\n");
        p.append("الأساسيات موجودة دايمًا: ").append(String.join("، ", staples)).append(".\n");
        if (!existing.isEmpty()) {
            p.append("متقترحش الأكلات دي لأنها ظاهرة للمستخدم بالفعل: ")
                    .append(String.join("، ", existing))
                    .append(".\n");
        }
        p.append("لكل أكلة: اسم، وصف قصير، الوقت الكلي بالدقايق، المستوى، عدد الأفراد، ")
                .append("المكونات بالكميات، والخطوات (من ٣ لـ ٥ خطوات، كل خطوة جملة قصيرة).");
        return p.toString();
    }

    private List<AiRecipe.Dish> parse(AiProvider p, String answer) {
        try {
            AiRecipe.Response r = json.readValue(answer, AiRecipe.Response.class);
            return r == null || r.dishes() == null ? List.of() : r.dishes();
        } catch (JsonProcessingException e) {
            log.warn("AI {} answer was not valid JSON: {}", p.id(), answer);
            throw new AiUnavailableException(p.label() + " رجّع رد مش مفهوم");
        }
    }
}
