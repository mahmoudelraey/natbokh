package sa.natbokh.api.settings.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.core.env.Environment;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.crypto.factory.PasswordEncoderFactories;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.config.AiProperties;
import sa.natbokh.api.ai.config.AiQuotaProperties;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.settings.dto.SettingsDtos.GroupView;
import sa.natbokh.api.settings.dto.SettingsDtos.ProviderRequest;
import sa.natbokh.api.settings.dto.SettingsDtos.ProviderView;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingView;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingsUpdate;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingsView;
import sa.natbokh.api.settings.model.AppSettings;
import sa.natbokh.api.settings.model.SettingDef;
import sa.natbokh.api.settings.model.SettingsChangedEvent;
import sa.natbokh.api.settings.repository.SettingsRepository.StoredProvider;
import sa.natbokh.api.settings.repository.SettingsRepository;
import sa.natbokh.api.tts.config.TtsProperties;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.function.Function;
import java.util.regex.Pattern;

/**
 * All app settings, kept in the database and edited from the admin (الإعدادات).
 *
 * - Defaults are seeded by Flyway (V10__seed_settings.sql), not by properties files.
 * - Secrets never go into git: API keys are typed in the admin and encrypted with
 *   SETTINGS_SECRET; the admin password is hashed.
 * - First start only: an empty admin password is taken from ADMIN_PASSWORD (or a random one is
 *   printed in the log), and keys still in the old .env (GROQ_API_KEY, AZURE_SPEECH_KEY…) are
 *   imported once, so an existing server keeps working. After that they can be deleted.
 * - Changes apply without a restart: the admin's save reloads at once, and the database
 *   is re-read every 30 seconds (for edits made directly in SQL).
 */
@Service
public class SettingsService {

    private static final Logger log = LoggerFactory.getLogger(SettingsService.class);

    static final String ENV_IMPORTED = "_env_imported";
    private static final Pattern PROVIDER_ID = Pattern.compile("[a-z0-9][a-z0-9-]{1,39}");
    private static final Set<String> PROVIDER_TYPES = Set.of("openai", "ollama");
    private static final String ACCOUNT_ID = "{ACCOUNT_ID}";

    private final SettingsRepository store;
    private final SettingsCrypto crypto;
    private final boolean secretConfigured;
    private final Consumer<SettingsChangedEvent> events;
    /** Environment variables (and backend/config/application.properties locally): first start only. */
    private final Function<String, String> env;
    private final ObjectMapper json = new ObjectMapper();
    private final PasswordEncoder encoder = PasswordEncoderFactories.createDelegatingPasswordEncoder();
    private final String cacheDir;
    /** Matches no password (used only if admin.password was emptied in SQL). */
    private final String lockedPassword = "{noop}" + UUID.randomUUID();

    private volatile AppSettings current;
    /** Secret keys (and "provider:<id>") saved with another SETTINGS_SECRET. */
    private volatile Set<String> unreadable = Set.of();

    @Autowired
    public SettingsService(SettingsRepository store,
                           Environment environment,
                           @Value("${app.settings.secret:}") String secret,
                           @Value("${spring.datasource.password:}") String dbPassword,
                           @Value("${app.tts.cache-dir:./data/tts}") String cacheDir,
                           ApplicationEventPublisher publisher) {
        this(environment::getProperty, store, cacheDir, secret, dbPassword, publisher::publishEvent);
    }

    SettingsService(Function<String, String> env, SettingsRepository store, String cacheDir, String secret,
                    String dbPassword, Consumer<SettingsChangedEvent> events) {
        this.store = store;
        this.env = env;
        this.events = events;
        this.cacheDir = cacheDir;
        this.secretConfigured = secret != null && !secret.isBlank();
        if (!secretConfigured) {
            log.warn("SETTINGS_SECRET is not set: API keys in the database are protected by a development key. "
                    + "Set SETTINGS_SECRET before the first start on a server.");
        }
        this.crypto = new SettingsCrypto(secretConfigured ? secret : "natbokh-dev-only:" + dbPassword);

        ensureAdminPassword();
        importOldEnvKeysOnce();
        this.current = load();
        log.info("Settings loaded from the database: {}", current);
    }

    /** The seed has no password (it's in git): ADMIN_PASSWORD, or a random one shown once in the log. */
    private void ensureAdminPassword() {
        String saved = store.loadSettings().get(SettingDef.ADMIN_PASSWORD.key);
        if (saved != null && !saved.isBlank()) {
            return;
        }
        String password = blankToNull(env.apply("ADMIN_PASSWORD"));
        if (password == null) {
            password = UUID.randomUUID().toString().replace("-", "").substring(0, 16);
            log.warn("No admin password yet. Admin login: {} / {}  (change it in الإعدادات)",
                    nz(store.loadSettings().get(SettingDef.ADMIN_USERNAME.key)), password);
        }
        store.saveSettings(Map.of(SettingDef.ADMIN_PASSWORD.key, encoder.encode(password)));
    }

    /**
     * Moving an existing server over: keys still in .env are copied in once, only where the
     * database has none. Names: AZURE_SPEECH_KEY / AZURE_SPEECH_REGION, and per AI service
     * &lt;ID&gt;_API_KEY or &lt;ID&gt;_API_TOKEN (and &lt;ID&gt;_ACCOUNT_ID for a {ACCOUNT_ID} in its URL).
     */
    private void importOldEnvKeysOnce() {
        Map<String, String> saved = store.loadSettings();
        if (saved.containsKey(ENV_IMPORTED)) {
            return;
        }
        List<String> imported = new ArrayList<>();
        Map<String, String> values = new LinkedHashMap<>();
        String azureKey = blankToNull(env.apply("AZURE_SPEECH_KEY"));
        if (azureKey != null && blankToNull(saved.get(SettingDef.TTS_KEY.key)) == null) {
            values.put(SettingDef.TTS_KEY.key, crypto.encrypt(azureKey));
            imported.add("AZURE_SPEECH_KEY");
        }
        String azureRegion = blankToNull(env.apply("AZURE_SPEECH_REGION"));
        if (azureRegion != null && blankToNull(saved.get(SettingDef.TTS_REGION.key)) == null) {
            values.put(SettingDef.TTS_REGION.key, azureRegion.strip());
            imported.add("AZURE_SPEECH_REGION");
        }
        for (StoredProvider p : store.loadProviders()) {
            String prefix = p.id().toUpperCase(Locale.ROOT).replace('-', '_');
            String apiKey = p.apiKey();
            if (apiKey == null || apiKey.isBlank()) {
                String fromEnv = blankToNull(env.apply(prefix + "_API_KEY"));
                if (fromEnv == null) {
                    fromEnv = blankToNull(env.apply(prefix + "_API_TOKEN"));
                }
                if (fromEnv != null) {
                    apiKey = crypto.encrypt(fromEnv.strip());
                    imported.add(prefix + " key");
                }
            }
            String baseUrl = p.baseUrl();
            String account = blankToNull(env.apply(prefix + "_ACCOUNT_ID"));
            if (baseUrl.contains(ACCOUNT_ID) && account != null) {
                baseUrl = baseUrl.replace(ACCOUNT_ID, account.strip());
                imported.add(prefix + "_ACCOUNT_ID");
            }
            if (!Objects.equals(apiKey, p.apiKey()) || !baseUrl.equals(p.baseUrl())) {
                store.saveProvider(new StoredProvider(p.id(), p.label(), p.type(), p.enabled(), baseUrl, apiKey,
                        p.model(), p.timeoutSeconds(), p.dailyLimit(), p.maxConcurrent(), p.maxTokens(),
                        p.extraBody(), p.sortOrder()));
            }
        }
        values.put(ENV_IMPORTED, Instant.now().toString());
        store.saveSettings(values);
        if (!imported.isEmpty()) {
            log.info("Copied from the environment into the database (once): {}. "
                    + "You can delete them from .env / application.properties now.", imported);
        }
    }

    // ---------------------------------------------------------------- reading

    /** The settings in use right now. Cheap: call it every time instead of keeping a copy. */
    public AppSettings current() {
        return current;
    }

    public boolean secretConfigured() {
        return secretConfigured;
    }

    /** Re-reads the database; publishes {@link SettingsChangedEvent} when something changed. */
    @Scheduled(initialDelayString = "${app.settings.refresh-seconds:30}000",
            fixedDelayString = "${app.settings.refresh-seconds:30}000")
    public void refresh() {
        try {
            reload();
        } catch (RuntimeException e) {
            log.warn("Could not re-read settings: {}", e.toString());
        }
    }

    synchronized void reload() {
        AppSettings before = current;
        AppSettings after = load();
        if (!after.equals(before)) {
            current = after;
            log.info("Settings changed: {}", after);
            events.accept(new SettingsChangedEvent(before, after));
        }
    }

    /** How a plain value is kept in the database. */
    private String storedForm(SettingDef def, String plain) {
        return switch (def.type) {
            case SECRET -> crypto.encrypt(blankToNull(plain));
            case PASSWORD -> plain == null || plain.isBlank() ? null : encoder.encode(plain);
            default -> plain;
        };
    }

    private AppSettings load() {
        Map<String, String> saved = store.loadSettings();
        Set<String> bad = new HashSet<>();
        Map<String, String> v = new LinkedHashMap<>();
        for (SettingDef def : SettingDef.values()) {
            boolean inDb = saved.containsKey(def.key);
            String raw = inDb ? saved.get(def.key) : null;
            v.put(def.key, switch (def.type) {
                case SECRET -> {
                    try {
                        yield nz(crypto.decrypt(raw));
                    } catch (SettingsCrypto.WrongSecretException e) {
                        bad.add(def.key);
                        yield "";
                    }
                }
                // Emptied in SQL: nobody can log in until a restart sets one (see ensureAdminPassword).
                case PASSWORD -> raw == null || raw.isBlank() ? lockedPassword : raw;
                default -> {
                    String fallback = def.defaultValue;
                    if (!inDb || raw == null) {
                        yield fallback;
                    }
                    try {
                        yield def.validate(raw);
                    } catch (BadRequestException e) {
                        log.warn("Ignoring bad saved setting {}={} ({}); using {}", def.key, raw, e.getMessage(), fallback);
                        yield fallback;
                    }
                }
            });
        }

        List<AiProperties.Provider> providers = new ArrayList<>();
        for (StoredProvider p : store.loadProviders()) {
            String key;
            try {
                key = crypto.decrypt(p.apiKey());
            } catch (SettingsCrypto.WrongSecretException e) {
                bad.add("provider:" + p.id());
                key = null;
            }
            providers.add(new AiProperties.Provider(p.id(), p.label(), p.type(), p.enabled(), p.baseUrl(), key,
                    p.model(), p.timeoutSeconds(), p.dailyLimit(), p.maxConcurrent(), p.maxTokens(),
                    fromJson(p.extraBody())));
        }
        if (!bad.isEmpty() && !bad.equals(unreadable)) {
            log.error("Saved secrets can't be read with this SETTINGS_SECRET (enter them again in the admin): {}", bad);
        }
        unreadable = Set.copyOf(bad);

        return new AppSettings(
                Integer.parseInt(v.get(SettingDef.AI_SUGGESTIONS_COUNT.key)),
                Integer.parseInt(v.get(SettingDef.AI_MAX_TOKENS.key)),
                Long.parseLong(v.get(SettingDef.AI_CACHE_MINUTES.key)),
                v.get(SettingDef.AI_CUISINE.key),
                new AiQuotaProperties(
                        Integer.parseInt(v.get(SettingDef.QUOTA_DEVICE.key)),
                        Integer.parseInt(v.get(SettingDef.QUOTA_IP.key)),
                        v.get(SettingDef.QUOTA_ZONE.key)),
                new AiProperties.Trust(
                        Integer.parseInt(v.get(SettingDef.TRUST_COMPLETIONS.key)),
                        Integer.parseInt(v.get(SettingDef.TRUST_DISLIKES.key)),
                        Integer.parseInt(v.get(SettingDef.TRUST_MIN_SECONDS.key)),
                        Double.parseDouble(v.get(SettingDef.TRUST_MIN_FRACTION.key))),
                new TtsProperties(
                        blankToNull(v.get(SettingDef.TTS_KEY.key)),
                        blankToNull(v.get(SettingDef.TTS_REGION.key)),
                        v.get(SettingDef.TTS_VOICE.key),
                        v.get(SettingDef.TTS_RATE.key),
                        Long.parseLong(v.get(SettingDef.TTS_MONTHLY_CHARS.key)),
                        cacheDir,
                        Integer.parseInt(v.get(SettingDef.TTS_TIMEOUT.key))),
                v.get(SettingDef.ADMIN_USERNAME.key),
                v.get(SettingDef.ADMIN_PASSWORD.key),
                Arrays.stream(v.get(SettingDef.CORS_ORIGINS.key).split(",")).map(String::strip)
                        .filter(s -> !s.isEmpty()).toList(),
                providers,
                SettingDef.splitList(v.get(SettingDef.AUTH_GOOGLE_CLIENT_IDS.key)),
                SettingDef.splitList(v.get(SettingDef.SHARE_ANDROID_SHA256.key)),
                blankToNull(v.get(SettingDef.PIXABAY_KEY.key)));
    }

    // ---------------------------------------------------------------- admin

    public SettingsView view() {
        Map<String, String> saved = store.loadSettings();
        AppSettings s = current;
        Set<String> bad = unreadable;
        Map<SettingDef.Group, List<SettingView>> groups = new LinkedHashMap<>();
        for (SettingDef def : SettingDef.values()) {
            String value = null;
            boolean set = false;
            String hint = null;
            if (def.type == SettingDef.Type.SECRET) {
                String plain = secretValue(def, s);
                set = plain != null && !plain.isEmpty();
                hint = set ? hint(plain) : null;
            } else if (def.type == SettingDef.Type.PASSWORD) {
                set = true;
            } else {
                value = plainValue(def, s, saved);
            }
            boolean numeric = def.type == SettingDef.Type.INT || def.type == SettingDef.Type.DECIMAL;
            groups.computeIfAbsent(def.group, g -> new ArrayList<>()).add(new SettingView(
                    def.key, def.type.name(), def.label, def.help,
                    numeric ? def.min : null, numeric ? def.max : null, def.choices,
                    value, set, hint, bad.contains(def.key)));
        }
        List<GroupView> groupViews = groups.entrySet().stream()
                .map(e -> new GroupView(e.getKey().name(), e.getKey().label, e.getValue()))
                .toList();
        List<ProviderView> providers = store.loadProviders().stream()
                .map(p -> providerView(p, s, bad))
                .toList();
        return new SettingsView(groupViews, providers, secretConfigured);
    }

    private static String secretValue(SettingDef def, AppSettings s) {
        return def == SettingDef.TTS_KEY ? s.tts().key() : null;
    }

    private String plainValue(SettingDef def, AppSettings s, Map<String, String> saved) {
        return switch (def) {
            case AI_SUGGESTIONS_COUNT -> Integer.toString(s.suggestionsCount());
            case AI_MAX_TOKENS -> Integer.toString(s.maxTokens());
            case AI_CACHE_MINUTES -> Long.toString(s.cacheMinutes());
            case AI_CUISINE -> s.cuisine();
            case QUOTA_DEVICE -> Integer.toString(s.quota().deviceDailyLimit());
            case QUOTA_IP -> Integer.toString(s.quota().ipDailyLimit());
            case QUOTA_ZONE -> s.quota().zone();
            case TRUST_COMPLETIONS -> Integer.toString(s.trust().completionsToTrust());
            case TRUST_DISLIKES -> Integer.toString(s.trust().dislikesToReject());
            case TRUST_MIN_SECONDS -> Integer.toString(s.trust().minSeconds());
            case TRUST_MIN_FRACTION -> Double.toString(s.trust().minTimeFraction());
            case TTS_REGION -> nz(s.tts().region());
            case TTS_VOICE -> s.tts().voice();
            case TTS_RATE -> s.tts().rate();
            case TTS_MONTHLY_CHARS -> Long.toString(s.tts().monthlyCharLimit());
            case TTS_TIMEOUT -> Integer.toString(s.tts().timeoutSeconds());
            case ADMIN_USERNAME -> s.adminUsername();
            case CORS_ORIGINS -> String.join(",", s.corsOrigins());
            default -> nz(saved.get(def.key));
        };
    }

    private ProviderView providerView(StoredProvider p, AppSettings s, Set<String> bad) {
        String key = s.providers().stream().filter(x -> x.id().equals(p.id())).findFirst()
                .map(AiProperties.Provider::apiKey).orElse(null);
        boolean set = key != null && !key.isEmpty();
        return new ProviderView(p.id(), p.label(), p.type(), p.enabled(), p.baseUrl(), set,
                set ? hint(key) : null, bad.contains("provider:" + p.id()), p.model(), p.timeoutSeconds(),
                p.dailyLimit(), p.maxConcurrent(), p.maxTokens(), fromJson(p.extraBody()), p.sortOrder());
    }

    /** Validates everything first, then saves, then applies at once. */
    public synchronized SettingsView update(SettingsUpdate req) {
        Map<String, String> toSave = new LinkedHashMap<>();
        Map<String, String> values = req.values() == null ? Map.of() : req.values();
        for (Map.Entry<String, String> e : values.entrySet()) {
            SettingDef def = SettingDef.byKey(e.getKey())
                    .orElseThrow(() -> new BadRequestException("إعداد مش معروف: " + e.getKey()));
            String raw = e.getValue();
            if (def.isSecret() && (raw == null || raw.isBlank())) {
                continue; // empty = keep the saved secret
            }
            toSave.put(def.key, storedForm(def, def.validate(raw)));
        }
        for (String key : req.clearSecrets() == null ? List.<String>of() : req.clearSecrets()) {
            SettingDef def = SettingDef.byKey(key)
                    .filter(d -> d.type == SettingDef.Type.SECRET)
                    .orElseThrow(() -> new BadRequestException("ده مش مفتاح سرّي: " + key));
            toSave.put(def.key, null);
        }
        if (!toSave.isEmpty()) {
            store.saveSettings(toSave);
            log.info("Admin changed settings: {}", toSave.keySet());
            reload();
        }
        return view();
    }

    public synchronized SettingsView saveProvider(String id, ProviderRequest req, boolean create) {
        String providerId = create ? nz(req.id()).strip() : id;
        if (!PROVIDER_ID.matcher(providerId).matches()) {
            throw new BadRequestException("الـ id: حروف إنجليزي صغيرة وأرقام و - بس (٢ لـ ٤٠)");
        }
        StoredProvider old = store.loadProviders().stream().filter(p -> p.id().equals(providerId))
                .findFirst().orElse(null);
        if (create && old != null) {
            throw new BadRequestException("فيه خدمة بنفس الـ id: " + providerId);
        }
        if (!create && old == null) {
            throw new NotFoundException("الخدمة دي مش موجودة: " + providerId);
        }

        String type = nz(req.type()).isBlank() ? "openai" : req.type().strip().toLowerCase();
        if (!PROVIDER_TYPES.contains(type)) {
            throw new BadRequestException("النوع لازم openai أو ollama");
        }
        String label = nz(req.label()).strip();
        if (label.isEmpty() || label.length() > 80) {
            throw new BadRequestException("لازم اسم للخدمة (لحد ٨٠ حرف)");
        }
        String baseUrl = nz(req.baseUrl()).strip();
        if (!baseUrl.matches("https?://\\S{3,490}")) {
            throw new BadRequestException("الرابط لازم يبدأ بـ http:// أو https://");
        }
        String model = nz(req.model()).strip();
        if (model.isEmpty() || model.length() > 200) {
            throw new BadRequestException("لازم اسم الموديل");
        }
        int timeout = range(req.timeoutSeconds(), 60, 5, 600, "المهلة");
        int daily = range(req.dailyLimit(), 0, 0, 1_000_000, "الحد اليومي");
        int concurrent = range(req.maxConcurrent(), 4, 1, 20, "الطلبات في نفس الوقت");
        Integer maxTokens = req.maxTokens() == null || req.maxTokens() == 0 ? null
                : range(req.maxTokens(), 0, 100, 32000, "أقصى طول");
        Map<String, String> extra = req.extraBody() == null ? Map.of() : req.extraBody();
        if (extra.size() > 20) {
            throw new BadRequestException("إعدادات إضافية كتير قوي");
        }

        String apiKey;
        if (Boolean.TRUE.equals(req.clearApiKey())) {
            apiKey = null;
        } else if (req.apiKey() != null && !req.apiKey().isBlank()) {
            apiKey = crypto.encrypt(req.apiKey().strip());
        } else {
            apiKey = old == null ? null : old.apiKey();
        }
        int order = req.sortOrder() != null ? req.sortOrder()
                : old != null ? old.sortOrder()
                : store.loadProviders().stream().mapToInt(StoredProvider::sortOrder).max().orElse(0) + 10;

        store.saveProvider(new StoredProvider(providerId, label, type,
                req.enabled() == null || req.enabled(), baseUrl, apiKey, model, timeout, daily, concurrent,
                maxTokens, toJson(extra), order));
        log.info("Admin {} AI service {}", create ? "added" : "changed", providerId);
        reload();
        return view();
    }

    public synchronized SettingsView deleteProvider(String id) {
        if (!store.deleteProvider(id)) {
            throw new NotFoundException("الخدمة دي مش موجودة: " + id);
        }
        log.info("Admin removed AI service {}", id);
        reload();
        return view();
    }

    // ---------------------------------------------------------------- helpers

    private static int range(Integer value, int fallback, int min, int max, String name) {
        int v = value == null ? fallback : value;
        if (v < min || v > max) {
            throw new BadRequestException(name + ": لازم بين " + min + " و " + max);
        }
        return v;
    }

    static String hint(String secret) {
        return secret.length() >= 12 ? "••••" + secret.substring(secret.length() - 4) : "••••";
    }

    private String toJson(Map<String, String> map) {
        if (map == null || map.isEmpty()) {
            return null;
        }
        try {
            return json.writeValueAsString(map);
        } catch (Exception e) {
            throw new BadRequestException("إعدادات إضافية مش صحيحة");
        }
    }

    private Map<String, String> fromJson(String text) {
        if (text == null || text.isBlank()) {
            return Map.of();
        }
        try {
            return json.readValue(text, new TypeReference<LinkedHashMap<String, String>>() {
            });
        } catch (Exception e) {
            log.warn("Ignoring bad extra_body JSON: {}", text);
            return Map.of();
        }
    }

    private static String nz(String s) {
        return s == null ? "" : s;
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s;
    }
}
