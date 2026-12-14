package sa.natbokh.api.settings.model;

import sa.natbokh.api.ai.config.AiProperties;
import sa.natbokh.api.ai.config.AiQuotaProperties;
import sa.natbokh.api.tts.config.TtsProperties;

import java.util.List;

/**
 * The settings in use right now (read from the database, secrets already decrypted).
 * Immutable: when the admin saves, a new snapshot replaces this one and
 * {@link SettingsChangedEvent} is published.
 */
public record AppSettings(
        int suggestionsCount,
        int maxTokens,
        long cacheMinutes,
        String cuisine,
        AiQuotaProperties quota,
        AiProperties.Trust trust,
        TtsProperties tts,
        String adminUsername,
        String adminPasswordHash,
        List<String> corsOrigins,
        List<AiProperties.Provider> providers,
        List<String> googleClientIds,
        List<String> androidCertSha256,
        String pixabayKey) {

    public AppSettings {
        corsOrigins = List.copyOf(corsOrigins);
        googleClientIds = List.copyOf(googleClientIds);
        androidCertSha256 = List.copyOf(androidCertSha256);
        providers = List.copyOf(providers);
    }

    /** Same AI services, counts and cuisine (so running AI bookkeeping can be kept). */
    public boolean sameAi(AppSettings o) {
        return o != null && suggestionsCount == o.suggestionsCount && maxTokens == o.maxTokens
                && cacheMinutes == o.cacheMinutes && cuisine.equals(o.cuisine) && providers.equals(o.providers);
    }

    @Override
    public String toString() {
        // Never log secrets.
        return "AppSettings[suggestions=" + suggestionsCount + ", providers="
                + providers.stream().map(AiProperties.Provider::id).toList() + ", quota=" + quota
                + ", trust=" + trust + ", tts=" + tts.voice() + "/" + (tts.isConfigured() ? "on" : "off") + "]";
    }
}
