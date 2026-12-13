package sa.natbokh.api.settings.repository;

import java.util.List;
import java.util.Map;

/** Where settings are kept (tables app_setting and ai_provider). Values arrive already encrypted. */
public interface SettingsRepository {

    Map<String, String> loadSettings();

    /** Insert or replace each key; a null value is stored as null. */
    void saveSettings(Map<String, String> values);

    List<StoredProvider> loadProviders();

    /** Insert or replace by id. */
    void saveProvider(StoredProvider provider);

    boolean deleteProvider(String id);

    /**
     * One AI service as stored: {@code apiKey} is encrypted, {@code extraBody} is a JSON object.
     */
    record StoredProvider(
            String id,
            String label,
            String type,
            boolean enabled,
            String baseUrl,
            String apiKey,
            String model,
            int timeoutSeconds,
            int dailyLimit,
            int maxConcurrent,
            Integer maxTokens,
            String extraBody,
            int sortOrder) {
    }
}
