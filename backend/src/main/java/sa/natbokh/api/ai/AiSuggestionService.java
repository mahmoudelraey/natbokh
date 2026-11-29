package sa.natbokh.api.ai;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PreDestroy;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.domain.Mood;
import sa.natbokh.api.service.CatalogService;
import sa.natbokh.api.service.NotFoundException;
import sa.natbokh.api.service.SuggestionRanker;
import sa.natbokh.api.web.dto.Dtos.DishDto;
import sa.natbokh.api.web.dto.Dtos.DishIngredientDto;
import sa.natbokh.api.web.dto.Dtos.SuggestionDto;
import sa.natbokh.api.web.dto.Dtos.SuggestionRequest;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.stream.Collectors;

/**
 * "اقتراحات ذكية": sends the user's ingredients to every AI provider that still has
 * free quota (Groq, Gemini, local Ollama…) <b>at the same time</b>. Each provider's
 * dishes are added to the job as soon as it answers, so the app can show the fastest
 * answer first and add the others when they arrive.
 *
 * - Providers that hit their free limit (429) are paused and skipped until it resets.
 * - Finished results are cached per (ingredients, meal, mood).
 * - Every AI dish is saved ({@link AiDishStore}). Saved dishes that fit the user's
 *   ingredients are shown first and, when there are enough, no AI is called at all.
 */
@Service
public class AiSuggestionService {

    private static final Logger log = LoggerFactory.getLogger(AiSuggestionService.class);

    private static final Duration JOB_TTL = Duration.ofMinutes(15);

    private static final Map<Meal, String> MEAL_AR = Map.of(
            Meal.BREAKFAST, "فطار", Meal.LUNCH, "غدا", Meal.DINNER, "عشا");
    private static final Map<Mood, String> MOOD_AR = Map.of(
            Mood.FAST, "سريع (أقل من ٣٠ دقيقة)",
            Mood.LIGHT, "خفيف",
            Mood.FAMILY, "يكفي العيلة كلها",
            Mood.HEALTHY, "صحي وقليل الدهون");

    static final String SYSTEM_PROMPT = """
            انت شيف بيتي شاطر بتساعد الناس في السعودية ومصر يطبخوا من اللي عندهم في البيت.
            قواعد مهمة:
            - اقترح أكلات حقيقية ومعروفة في البيوت العربية فقط. متخترعش أكلات غريبة.
            - اكتب كل حاجة بالعربي البسيط.
            - لما تستخدم مكون من اللي عند المستخدم، اكتب اسمه بالظبط زي ما هو مكتوب.
            - الكميات واقعية والوحدات بسيطة: حبة، كيلو، جرام، كوب، ملعقة، معلقة صغيرة، علبة.
            - كل خطوة جملة واحدة واضحة. "minutes" هو وقت المؤقت للخطوة (0 لو مفيش انتظار).
            - رد بـ JSON فقط حسب الشكل المطلوب.
            """;

    static final String SAVED_ID = "saved";
    static final String TRUSTED_LABEL = "مجرَّبة";
    static final String SAVED_LABEL = "محفوظة";

    /** Shown to users instead of any provider's own error (they never see provider names). */
    static final String BUSY_MESSAGE = "المساعد الذكي مشغول دلوقتي، جرّب كمان شوية";
    static final String NOTHING_FOUND = "المساعد مالقاش اقتراحات مناسبة، جرّب تزوّد مكونات";
    static final int MAX_MISSING_SAVED = 2;

    private final List<ProviderSlot> slots;
    private final CatalogService catalog;
    private final AiDishStore store;
    private final ObjectMapper json;
    private final int count;
    private final Duration cacheTtl;
    private final ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor();
    private final Map<String, AiJob> jobs = new ConcurrentHashMap<>();
    private final Map<String, Cached> cache = new ConcurrentHashMap<>();

    private record Cached(Instant at, AiJob.Snapshot value) {
    }

    @Autowired
    public AiSuggestionService(AiProperties props, CatalogService catalog, ObjectMapper json, AiDishStore store) {
        this(buildSlots(props, json), catalog, json, store, props.suggestionsCount(), props.cacheMinutes());
    }

    AiSuggestionService(List<ProviderSlot> slots, CatalogService catalog, ObjectMapper json, AiDishStore store,
                        int count, long cacheMinutes) {
        this.slots = List.copyOf(slots);
        this.catalog = catalog;
        this.store = store;
        this.json = json;
        this.count = Math.max(1, count);
        this.cacheTtl = Duration.ofMinutes(cacheMinutes);
        log.info("AI providers: {}", this.slots.stream()
                .map(s -> s.provider().id() + "(" + s.provider().model() + ", "
                        + (s.provider().isConfigured() ? "on" : "off") + ")")
                .collect(Collectors.joining(", ")));
    }

    private static List<ProviderSlot> buildSlots(AiProperties props, ObjectMapper json) {
        List<ProviderSlot> out = new ArrayList<>();
        for (AiProperties.Provider p : props.providers()) {
            if (p.id() == null || p.id().isBlank()) {
                continue;
            }
            AiProvider provider = "ollama".equalsIgnoreCase(p.type())
                    ? new OllamaClient(p, json)
                    : new OpenAiCompatibleProvider(p, json);
            int maxTokens = p.maxTokens() != null && p.maxTokens() > 0 ? p.maxTokens() : props.maxTokens();
            out.add(new ProviderSlot(provider, p.dailyLimit(), p.maxConcurrent(), maxTokens, Clock.systemUTC()));
        }
        return out;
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
     * Starts a job: every provider with free quota gets the request in parallel.
     *
     * @param fresh true to ignore the cache ("اقتراحات تانية")
     */
    public AiJob start(SuggestionRequest request, boolean fresh) {
        purgeOldJobs();
        Set<String> have = new TreeSet<>(request.ingredients());
        String key = String.join(",", have) + "|" + request.meal() + "|" + request.mood();

        Cached hit = cache.get(key);
        if (!fresh && hit != null && hit.at().plus(cacheTtl).isAfter(Instant.now())) {
            AiJob job = AiJob.fromCache(UUID.randomUUID().toString(), hit.value());
            jobs.put(job.id(), job);
            return job;
        }

        AiMapperContext ctx = new AiMapperContext(new AiDishMapper(catalog.listIngredients()),
                catalog.listDishes().stream().map(DishDto::name).toList());

        // 1) Dishes saved from earlier AI answers that fit (skipped for "اقتراحات تانية").
        List<AiJob.Item> saved = fresh ? List.of()
                : savedMatches(have, ctx.mapper().staples(), request.meal(), request.mood());
        if (saved.size() >= count) {
            AiJob job = new AiJob(UUID.randomUUID().toString(), List.of());
            job.addSaved(saved);
            jobs.put(job.id(), job);
            log.info("AI request [{}] answered from {} saved dishes, no AI call", key, saved.size());
            return job;
        }

        // 2) Every provider that still has free quota, in parallel.
        List<ProviderSlot> chosen = new ArrayList<>();
        for (ProviderSlot s : slots) {
            if (s.tryAcquire()) {
                chosen.add(s);
            }
        }
        if (chosen.isEmpty() && saved.isEmpty()) {
            throw new AiUnavailableException(BUSY_MESSAGE);
        }

        // Ask for dishes we don't already show: catalog + the saved ones above.
        List<String> avoid = new ArrayList<>(ctx.existing());
        saved.forEach(i -> avoid.add(i.suggestion().dish().name()));
        String prompt = userPrompt(have, ctx.mapper().staples(), request.meal(), request.mood(), avoid);
        // Different seed per request so "fresh" results never reuse old dish ids.
        String seed = Long.toString(Math.abs((key + System.nanoTime()).hashCode()), 36);

        AiJob job = new AiJob(UUID.randomUUID().toString(), chosen.stream().map(ProviderSlot::provider).toList());
        job.addSaved(saved);
        job.onDone(snap -> {
            if (!snap.results().isEmpty()) {
                cache.put(key, new Cached(Instant.now(), snap));
            }
        });
        jobs.put(job.id(), job);

        for (ProviderSlot slot : chosen) {
            executor.submit(() -> run(slot, job, ctx, prompt, have, request, seed, key));
        }
        return job;
    }

    private record AiMapperContext(AiDishMapper mapper, List<String> existing) {
    }

    private void run(ProviderSlot slot, AiJob job, AiMapperContext ctx, String prompt, Set<String> have,
                     SuggestionRequest request, String seed, String key) {
        AiProvider p = slot.provider();
        long started = System.currentTimeMillis();
        try {
            String answer = p.chatJson(SYSTEM_PROMPT, prompt, AiRecipe.schema(), 0.7, slot.maxTokens());
            long ms = System.currentTimeMillis() - started;
            List<SuggestionDto> mapped = ctx.mapper().toSuggestions(
                    // Ids must not reveal the provider: use its position, not its name.
                    parse(p, answer), new HashSet<>(have), request.mood(), request.meal(),
                    seed + "p" + slots.indexOf(slot));
            List<SuggestionDto> list = persist(p, mapped, have, ctx.mapper().staples()).stream()
                    .filter(s -> s.missing().size() <= 3)
                    .limit(count)
                    .toList();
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
    public record PublicItem(String source, SuggestionDto suggestion) {
    }

    public record PublicJob(String id, boolean done, int pending, List<PublicItem> results, String error) {
    }

    /**
     * Hides which AI services we use. {@code source}: "ai" (new), "saved" (from an earlier
     * answer) or "trusted" (cooked and liked by users). {@code error} is a generic message,
     * only when everything finished without a single dish.
     */
    public static PublicJob toPublic(AiJob.Snapshot s) {
        int pending = (int) s.providers().stream().filter(p -> p.status() == AiJob.Status.PENDING).count();
        List<PublicItem> items = s.results().stream()
                .map(i -> new PublicItem(
                        !SAVED_ID.equals(i.provider()) ? "ai" : TRUSTED_LABEL.equals(i.label()) ? "trusted" : "saved",
                        i.suggestion()))
                .toList();
        String error = null;
        if (s.done() && items.isEmpty()) {
            boolean allBusy = s.providers().stream()
                    .allMatch(p -> p.message() == null || !p.message().contains("مفيش اقتراحات"));
            error = allBusy ? BUSY_MESSAGE : NOTHING_FOUND;
        }
        return new PublicJob(s.id(), s.done(), pending, items, error);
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
        for (SuggestionDto s : mapped) {
            try {
                AiDishStore.StoredDish stored = store.save(p.id(), s.dish());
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

    /** Saved dishes that fit what the user has (same rules as the normal suggestions). */
    private List<AiJob.Item> savedMatches(Set<String> have, Set<String> staples, Meal meal, Mood mood) {
        List<AiDishStore.StoredDish> stored;
        try {
            stored = store.findReusable(meal, 300);
        } catch (RuntimeException e) {
            log.warn("Could not read saved AI dishes: {}", e.toString());
            return List.of();
        }
        Map<String, AiDishStore.StoredDish> byId = new LinkedHashMap<>();
        stored.forEach(d -> byId.put(d.id(), d));
        List<SuggestionRanker.Candidate> candidates = stored.stream()
                .map(d -> new SuggestionRanker.Candidate(d.id(),
                        d.dish().ingredients().stream().map(DishIngredientDto::name).toList(),
                        d.dish().moods() == null ? Set.of() : d.dish().moods(),
                        d.dish().meals() == null ? Set.of() : d.dish().meals(),
                        d.dish().minutes()))
                .toList();
        return SuggestionRanker.rank(candidates, have, staples, mood, meal, MAX_MISSING_SAVED).stream()
                .limit(count)
                .map(r -> {
                    AiDishStore.StoredDish d = byId.get(r.id());
                    String label = d.status() == AiDishStatus.TRUSTED ? TRUSTED_LABEL : SAVED_LABEL;
                    return new AiJob.Item(SAVED_ID, label, new SuggestionDto(d.dish(), r.missing(), r.percent()));
                })
                .toList();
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

    private void purgeOldJobs() {
        Instant cutoff = Instant.now().minus(JOB_TTL);
        jobs.values().removeIf(j -> j.createdAt().isBefore(cutoff));
    }

    private String userPrompt(Set<String> have, Set<String> staples, Meal meal, Mood mood, List<String> existing) {
        StringBuilder p = new StringBuilder();
        p.append("المكونات اللي عندي: ").append(String.join("، ", have)).append(".\n");
        p.append("الأساسيات موجودة دايمًا: ").append(String.join("، ", staples)).append(".\n");
        if (meal != null) {
            p.append("الوجبة: ").append(MEAL_AR.get(meal)).append(".\n");
        }
        if (mood != null) {
            p.append("المود: ").append(MOOD_AR.get(mood)).append(".\n");
        }
        p.append("اقترح ").append(count).append(" أكلات مختلفة عن بعض بالظبط.\n");
        p.append("كل أكلة لازم تعتمد أساسًا على المكونات اللي عندي، ومسموح بمكونين زيادة بالكتير.\n");
        if (!existing.isEmpty()) {
            p.append("متقترحش الأكلات دي لأنها موجودة عندنا بالفعل: ")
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
