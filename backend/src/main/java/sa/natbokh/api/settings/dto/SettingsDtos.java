package sa.natbokh.api.settings.dto;

import java.util.List;
import java.util.Map;

/** Admin الإعدادات page. Secrets are never sent back: only whether they are set and their last characters. */
public final class SettingsDtos {

    private SettingsDtos() {
    }

    public record SettingsView(
            List<GroupView> groups,
            List<ProviderView> providers,
            /** False while SETTINGS_SECRET isn't set (a development key protects the secrets). */
            boolean secretConfigured) {
    }

    public record GroupView(String id, String label, List<SettingView> settings) {
    }

    public record SettingView(
            String key,
            String type,
            String label,
            String help,
            Double min,
            Double max,
            List<String> choices,
            /** Null for secrets and passwords. */
            String value,
            boolean secretSet,
            String secretHint,
            /** Saved with another SETTINGS_SECRET: must be entered again. */
            boolean unreadable) {
    }

    public record ProviderView(
            String id,
            String label,
            String type,
            boolean enabled,
            String baseUrl,
            boolean apiKeySet,
            String apiKeyHint,
            boolean apiKeyUnreadable,
            String model,
            int timeoutSeconds,
            int dailyLimit,
            int maxConcurrent,
            Integer maxTokens,
            Map<String, String> extraBody,
            int sortOrder) {
    }

    /**
     * General settings to change. A secret or password left empty keeps the saved one;
     * {@code clearSecrets} removes secrets (e.g. turn the Azure voice off).
     */
    public record SettingsUpdate(Map<String, String> values, List<String> clearSecrets) {
    }

    /** One AI service. {@code apiKey} empty = keep the saved key; {@code clearApiKey} removes it. */
    public record ProviderRequest(
            String id,
            String label,
            String type,
            Boolean enabled,
            String baseUrl,
            String apiKey,
            Boolean clearApiKey,
            String model,
            Integer timeoutSeconds,
            Integer dailyLimit,
            Integer maxConcurrent,
            Integer maxTokens,
            Map<String, String> extraBody,
            Integer sortOrder) {
    }
}
