package sa.natbokh.api.settings.service;

import org.junit.jupiter.api.Test;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.settings.dto.SettingsDtos.ProviderRequest;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingsUpdate;
import sa.natbokh.api.settings.model.SettingDef;
import sa.natbokh.api.settings.model.SettingsChangedEvent;
import sa.natbokh.api.settings.repository.SettingsRepository.StoredProvider;
import sa.natbokh.api.settings.repository.SettingsRepository;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class SettingsServiceTest {

    /** The tables after Flyway V9 + V10 (defaults, no secrets). */
    static class MemStore implements SettingsRepository {
        final Map<String, String> settings = new LinkedHashMap<>();
        final Map<String, StoredProvider> providers = new LinkedHashMap<>();

        MemStore() {
            for (SettingDef d : SettingDef.values()) {
                settings.put(d.key, d.defaultValue);
            }
            providers.put("groq", new StoredProvider("groq", "Groq", "openai", true, "https://api.groq.com/openai/v1",
                    null, "openai/gpt-oss-120b", 60, 1000, 4, 4000, "{\"reasoning_effort\":\"low\"}", 10));
            providers.put("cloudflare", new StoredProvider("cloudflare", "Cloudflare", "openai", false,
                    "https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/ai/v1", null, "m", 60, 0, 4, null,
                    null, 30));
        }

        public Map<String, String> loadSettings() {
            return new LinkedHashMap<>(settings);
        }

        public void saveSettings(Map<String, String> values) {
            settings.putAll(values);
        }

        public List<StoredProvider> loadProviders() {
            return providers.values().stream().sorted(Comparator.comparingInt(StoredProvider::sortOrder)).toList();
        }

        public void saveProvider(StoredProvider p) {
            providers.put(p.id(), p);
        }

        public boolean deleteProvider(String id) {
            return providers.remove(id) != null;
        }
    }

    private static SettingsService service(MemStore store, Map<String, String> env, String secret,
                                           List<SettingsChangedEvent> events) {
        return new SettingsService(env::get, store, "/tts", secret, "db", events::add);
    }

    @Test
    void defaultsComeFromTheDatabaseSeed() {
        SettingsService s = service(new MemStore(), Map.of(), "secret", new ArrayList<>());
        assertEquals(10, s.current().quota().deviceDailyLimit());
        assertEquals(5, s.current().suggestionsCount());
        assertEquals("low", s.current().providers().get(0).extraBody().get("reasoning_effort"));
        assertNull(s.current().providers().get(0).apiKey());
    }

    @Test
    void firstStartSetsAdminPasswordAndImportsOldEnvKeysOnce() {
        MemStore store = new MemStore();
        Map<String, String> env = new HashMap<>(Map.of(
                "ADMIN_PASSWORD", "first-password",
                "GROQ_API_KEY", "gsk_secret_value_WXYZ",
                "CLOUDFLARE_API_TOKEN", "cf-token-1234567",
                "CLOUDFLARE_ACCOUNT_ID", "acc123",
                "AZURE_SPEECH_KEY", "azure-key-0123456789",
                "AZURE_SPEECH_REGION", "westeurope"));
        SettingsService s = service(store, env, "secret", new ArrayList<>());

        assertNotNull(store.settings.get("admin.password"));
        assertNotEquals("first-password", store.settings.get("admin.password")); // stored as a hash
        assertTrue(store.providers.get("groq").apiKey().startsWith("v1:"));
        assertFalse(store.providers.get("groq").apiKey().contains("gsk_secret"));
        assertEquals("gsk_secret_value_WXYZ", s.current().providers().get(0).apiKey());
        assertEquals("https://api.cloudflare.com/client/v4/accounts/acc123/ai/v1",
                s.current().providers().get(1).baseUrl());
        assertEquals("cf-token-1234567", s.current().providers().get(1).apiKey());
        assertTrue(s.current().tts().isConfigured());

        // Cleared in the admin: a restart with the old .env doesn't bring it back.
        s.update(new SettingsUpdate(Map.of(), List.of("tts.key")));
        SettingsService again = service(store, env, "secret", new ArrayList<>());
        assertNull(again.current().tts().key());
    }

    @Test
    void noAdminPasswordAnywhereGivesARandomOne() {
        MemStore store = new MemStore();
        service(store, Map.of(), "secret", new ArrayList<>());
        assertNotNull(store.settings.get("admin.password"));
    }

    @Test
    void updatesApplyAtOnceAndPublishAnEvent() {
        List<SettingsChangedEvent> events = new ArrayList<>();
        SettingsService s = service(new MemStore(), Map.of("AZURE_SPEECH_KEY", "azure-key-0123456789"), "secret", events);

        s.update(new SettingsUpdate(Map.of("quota.device-daily-limit", "25", "tts.key", ""), List.of()));

        assertEquals(25, s.current().quota().deviceDailyLimit());
        assertEquals("azure-key-0123456789", s.current().tts().key()); // empty secret = keep
        assertEquals(1, events.size());
    }

    @Test
    void badValuesAreRejectedAndNothingIsSaved() {
        MemStore store = new MemStore();
        SettingsService s = service(store, Map.of(), "secret", new ArrayList<>());
        String before = store.settings.get("quota.ip-daily-limit");

        assertThrows(BadRequestException.class, () -> s.update(new SettingsUpdate(
                Map.of("quota.ip-daily-limit", "5", "quota.device-daily-limit", "many"), null)));
        assertThrows(BadRequestException.class, () -> s.update(new SettingsUpdate(Map.of("quota.zone", "Mars/Base"), null)));
        assertThrows(BadRequestException.class, () -> s.update(new SettingsUpdate(Map.of("unknown", "1"), null)));
        assertEquals(before, store.settings.get("quota.ip-daily-limit"));
    }

    @Test
    void badValueEditedInSqlFallsBackToTheDefault() {
        MemStore store = new MemStore();
        store.settings.put("quota.ip-daily-limit", "lots");
        SettingsService s = service(store, Map.of(), "secret", new ArrayList<>());
        assertEquals(40, s.current().quota().ipDailyLimit());
    }

    @Test
    void providerKeyIsKeptWhenEditingAndNeverShown() {
        SettingsService s = service(new MemStore(), Map.of("GROQ_API_KEY", "gsk_secret_value_WXYZ"), "secret",
                new ArrayList<>());

        s.saveProvider("groq", new ProviderRequest(null, "Groq", "openai", false, "https://api.groq.com/openai/v1",
                "", null, "gpt-oss", 60, 1000, 4, null, Map.of(), null), false);

        assertFalse(s.current().providers().get(0).enabled());
        assertEquals("gsk_secret_value_WXYZ", s.current().providers().get(0).apiKey());
        String view = s.view().toString();
        assertFalse(view.contains("gsk_secret"));
        assertTrue(view.contains("WXYZ"));
    }

    @Test
    void anotherSecretCantReadTheKeysButStillStarts() {
        MemStore store = new MemStore();
        service(store, Map.of("GROQ_API_KEY", "gsk_secret_value_WXYZ"), "secret", new ArrayList<>());
        SettingsService other = service(store, Map.of(), "another", new ArrayList<>());
        assertNull(other.current().providers().get(0).apiKey());
        assertTrue(other.view().providers().get(0).apiKeyUnreadable());
    }
}
