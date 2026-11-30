package sa.natbokh.api.ai;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

import java.util.List;
import java.util.Map;

/** Everything under {@code app.ai} in application.yml. */
@ConfigurationProperties("app.ai")
public record AiProperties(
        @DefaultValue("2") int suggestionsCount,
        @DefaultValue("1400") int maxTokens,
        @DefaultValue("60") long cacheMinutes,
        List<Provider> providers,
        @DefaultValue Trust trust,
        // Kitchen the AI cooks from (see Cuisine). EGYPTIAN for now.
        @DefaultValue("EGYPTIAN") String cuisine) {

    public AiProperties {
        providers = providers == null ? List.of() : List.copyOf(providers);
        trust = trust == null ? Trust.DEFAULTS : trust;
    }

    /**
     * When a saved AI dish becomes TRUSTED (shown in the catalog) or REJECTED.
     *
     * @param completionsToTrust devices that cooked it to the end (and liked it at least as much as not)
     * @param dislikesToReject   👎 votes (more than 👍) that pull a dish back
     * @param minSeconds         a completion counts only after at least this many seconds…
     * @param minTimeFraction    …and at least this share of the recipe's step timers
     */
    public record Trust(
            @DefaultValue("1") int completionsToTrust,
            @DefaultValue("3") int dislikesToReject,
            @DefaultValue("60") int minSeconds,
            @DefaultValue("0.5") double minTimeFraction) {

        public static final Trust DEFAULTS = new Trust(1, 3, 60, 0.5);
    }

    /**
     * @param type        "openai" (any OpenAI-compatible API: Groq, Gemini, OpenRouter, Cerebras…) or "ollama"
     * @param dailyLimit  stop calling after this many requests per UTC day (0 = no limit; 429s still pause it)
     * @param maxTokens   optional override of app.ai.max-tokens (reasoning models need more)
     * @param extraBody   extra JSON fields sent as-is, e.g. reasoning_effort: low
     */
    public record Provider(
            String id,
            String label,
            @DefaultValue("openai") String type,
            @DefaultValue("true") boolean enabled,
            String baseUrl,
            String apiKey,
            String model,
            @DefaultValue("60") long timeoutSeconds,
            @DefaultValue("0") int dailyLimit,
            @DefaultValue("4") int maxConcurrent,
            Integer maxTokens,
            Map<String, String> extraBody) {

        public Provider {
            extraBody = extraBody == null ? Map.of() : Map.copyOf(extraBody);
            label = label == null || label.isBlank() ? id : label;
        }
    }
}
