package sa.natbokh.api.settings.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Repository
public class JdbcSettingsRepository implements SettingsRepository {

    private final JdbcTemplate jdbc;

    public JdbcSettingsRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public Map<String, String> loadSettings() {
        Map<String, String> out = new LinkedHashMap<>();
        jdbc.query("SELECT setting_key, value FROM app_setting",
                rs -> {
                    out.put(rs.getString(1), rs.getString(2));
                });
        return out;
    }

    @Override
    @Transactional
    public void saveSettings(Map<String, String> values) {
        values.forEach((key, value) -> jdbc.update("""
                INSERT INTO app_setting (setting_key, value, updated_at) VALUES (?, ?, now())
                ON CONFLICT (setting_key) DO UPDATE SET value = EXCLUDED.value, updated_at = now()
                """, key, value));
    }

    @Override
    public List<StoredProvider> loadProviders() {
        return jdbc.query("""
                SELECT id, label, type, enabled, base_url, api_key, model, timeout_seconds,
                       daily_limit, max_concurrent, max_tokens, extra_body, sort_order
                  FROM ai_provider
                 ORDER BY sort_order, id
                """, (rs, i) -> new StoredProvider(
                rs.getString("id"),
                rs.getString("label"),
                rs.getString("type"),
                rs.getBoolean("enabled"),
                rs.getString("base_url"),
                rs.getString("api_key"),
                rs.getString("model"),
                rs.getInt("timeout_seconds"),
                rs.getInt("daily_limit"),
                rs.getInt("max_concurrent"),
                (Integer) rs.getObject("max_tokens"),
                rs.getString("extra_body"),
                rs.getInt("sort_order")));
    }

    @Override
    public void saveProvider(StoredProvider p) {
        jdbc.update("""
                INSERT INTO ai_provider (id, label, type, enabled, base_url, api_key, model, timeout_seconds,
                                         daily_limit, max_concurrent, max_tokens, extra_body, sort_order, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, now())
                ON CONFLICT (id) DO UPDATE SET
                    label = EXCLUDED.label, type = EXCLUDED.type, enabled = EXCLUDED.enabled,
                    base_url = EXCLUDED.base_url, api_key = EXCLUDED.api_key, model = EXCLUDED.model,
                    timeout_seconds = EXCLUDED.timeout_seconds, daily_limit = EXCLUDED.daily_limit,
                    max_concurrent = EXCLUDED.max_concurrent, max_tokens = EXCLUDED.max_tokens,
                    extra_body = EXCLUDED.extra_body, sort_order = EXCLUDED.sort_order, updated_at = now()
                """, p.id(), p.label(), p.type(), p.enabled(), p.baseUrl(), p.apiKey(), p.model(),
                p.timeoutSeconds(), p.dailyLimit(), p.maxConcurrent(), p.maxTokens(), p.extraBody(),
                p.sortOrder());
    }

    @Override
    public boolean deleteProvider(String id) {
        return jdbc.update("DELETE FROM ai_provider WHERE id = ?", id) > 0;
    }
}
