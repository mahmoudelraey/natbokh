package sa.natbokh.api.ai.config;

import sa.natbokh.api.settings.service.SettingsService;

import java.util.Map;

/**
 * Shapes of the AI settings. The values themselves live in the database (tables
 * {@code app_setting} and {@code ai_provider}, seeded by Flyway) and are edited in the
 * admin: الإعدادات. See {@link sa.natbokh.api.settings.service.SettingsService}.
 */
public final class AiProperties {

    private AiProperties() {
    }

    /**
     * When a saved AI dish becomes TRUSTED (shown in the catalog) or REJECTED.
     *
     * @param completionsToTrust devices that cooked it to the end (and liked it at least as much as not)
     * @param dislikesToReject   👎 votes (more than 👍) that pull a dish back
     * @param minSeconds         a completion counts only after at least this many seconds…
     * @param minTimeFraction    …and at least this share of the recipe's step timers
     */
    public record Trust(int completionsToTrust, int dislikesToReject, int minSeconds, double minTimeFraction) {

        public static final Trust DEFAULTS = new Trust(1, 3, 60, 0.5);
    }

    /**
     * One AI service (row of {@code ai_provider}).
     *
     * @param type        "openai" (any OpenAI-compatible API: Groq, Gemini, OpenRouter, Cerebras…) or "ollama"
     * @param dailyLimit  stop calling after this many requests per UTC day (0 = no limit; 429s still pause it)
     * @param maxTokens   optional override of the general max tokens (reasoning models need more)
     * @param extraBody   extra JSON fields sent as-is, e.g. reasoning_effort: low
     */
    public record Provider(
            String id,
            String label,
            String type,
            boolean enabled,
            String baseUrl,
            String apiKey,
            String model,
            long timeoutSeconds,
            int dailyLimit,
            int maxConcurrent,
            Integer maxTokens,
            Map<String, String> extraBody) {

        public Provider {
            type = type == null || type.isBlank() ? "openai" : type;
            extraBody = extraBody == null ? Map.of() : Map.copyOf(extraBody);
            label = label == null || label.isBlank() ? id : label;
        }

        @Override
        public String toString() {
            // Never log the API key.
            return "Provider[" + id + ", " + type + ", " + model + (enabled ? "" : ", off") + "]";
        }
    }
}
