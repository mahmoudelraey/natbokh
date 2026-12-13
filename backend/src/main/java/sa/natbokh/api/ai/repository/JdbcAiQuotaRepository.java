package sa.natbokh.api.ai.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.time.LocalDate;
import java.util.List;

@Repository
public class JdbcAiQuotaRepository implements AiQuotaRepository {

    private final JdbcTemplate jdbc;

    public JdbcAiQuotaRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public int tryIncrement(String key, LocalDate day, int limit) {
        if (limit <= 0) {
            return -1;
        }
        // One atomic statement: two phones (or two taps) can't both pass the limit.
        List<Integer> used = jdbc.query("""
                INSERT INTO ai_usage (usage_key, day, used) VALUES (?, ?, 1)
                ON CONFLICT (usage_key, day) DO UPDATE SET used = ai_usage.used + 1
                 WHERE ai_usage.used < ?
                RETURNING used
                """, (rs, i) -> rs.getInt(1), key, Date.valueOf(day), limit);
        return used.isEmpty() ? -1 : used.get(0);
    }

    @Override
    public void decrement(String key, LocalDate day) {
        jdbc.update("UPDATE ai_usage SET used = GREATEST(used - 1, 0) WHERE usage_key = ? AND day = ?",
                key, Date.valueOf(day));
    }

    @Override
    public int used(String key, LocalDate day) {
        List<Integer> used = jdbc.query("SELECT used FROM ai_usage WHERE usage_key = ? AND day = ?",
                (rs, i) -> rs.getInt(1), key, Date.valueOf(day));
        return used.isEmpty() ? 0 : used.get(0);
    }

    @Override
    public void deleteBefore(LocalDate day) {
        jdbc.update("DELETE FROM ai_usage WHERE day < ?", Date.valueOf(day));
    }
}
