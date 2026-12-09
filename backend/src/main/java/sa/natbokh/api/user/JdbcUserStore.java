package sa.natbokh.api.user;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public class JdbcUserStore implements UserStore {

    private static final RowMapper<UserAccount> USER = (rs, i) ->
            new UserAccount(rs.getLong("id"), rs.getString("phone"), rs.getString("name"));

    private static final RowMapper<CookedEntry> COOKED = (rs, i) -> new CookedEntry(
            rs.getLong("id"), rs.getString("dish_id"), rs.getString("dish_name"),
            rs.getString("dish_json"), rs.getTimestamp("cooked_at").toInstant());

    private final JdbcTemplate jdbc;

    public JdbcUserStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public UserAccount upsert(String phone, String name) {
        return jdbc.queryForObject("""
                INSERT INTO app_user (phone, name) VALUES (?, cast(? as varchar))
                ON CONFLICT (phone) DO UPDATE
                   SET name = COALESCE(cast(? as varchar), app_user.name),
                       last_login = now()
                RETURNING id, phone, name
                """, USER, phone, name, name);
    }

    @Override
    public void saveSession(String tokenHash, long userId) {
        jdbc.update("INSERT INTO user_session (token_hash, user_id) VALUES (?, ?)", tokenHash, userId);
    }

    @Override
    public Optional<UserAccount> userBySession(String tokenHash) {
        List<UserAccount> users = jdbc.query("""
                UPDATE user_session s SET last_seen = now()
                  FROM app_user u
                 WHERE s.token_hash = ? AND u.id = s.user_id
                RETURNING u.id, u.phone, u.name
                """, USER, tokenHash);
        return users.stream().findFirst();
    }

    @Override
    public void deleteSession(String tokenHash) {
        jdbc.update("DELETE FROM user_session WHERE token_hash = ?", tokenHash);
    }

    @Override
    public void deleteUser(long userId) {
        jdbc.update("DELETE FROM app_user WHERE id = ?", userId);
    }

    @Override
    public long addCooked(long userId, String dishId, String dishName, String dishJson, Instant cookedAt) {
        Long id = jdbc.queryForObject("""
                INSERT INTO cooked_dish (user_id, dish_id, dish_name, dish_json, cooked_at)
                VALUES (?, ?, ?, ?, ?) RETURNING id
                """, Long.class, userId, dishId, dishName, dishJson, Timestamp.from(cookedAt));
        return id == null ? 0 : id;
    }

    @Override
    public List<CookedEntry> cookedSince(long userId, Instant since, int limit) {
        return jdbc.query("""
                SELECT id, dish_id, dish_name, dish_json, cooked_at FROM cooked_dish
                 WHERE user_id = ? AND cooked_at >= ?
                 ORDER BY cooked_at DESC LIMIT ?
                """, COOKED, userId, Timestamp.from(since), limit);
    }

    @Override
    public boolean deleteCooked(long userId, long entryId) {
        return jdbc.update("DELETE FROM cooked_dish WHERE id = ? AND user_id = ?", entryId, userId) > 0;
    }

    @Override
    public List<TrendingDish> mostCookedSince(Instant since, int limit) {
        return jdbc.query("""
                SELECT t.dish_id, t.cooks, latest.dish_name, latest.dish_json
                  FROM (SELECT dish_id, COUNT(DISTINCT user_id) AS cooks, MAX(cooked_at) AS last_at
                          FROM cooked_dish
                         WHERE cooked_at >= ?
                         GROUP BY dish_id
                         ORDER BY cooks DESC, last_at DESC
                         LIMIT ?) t
                  CROSS JOIN LATERAL (
                        SELECT dish_name, dish_json FROM cooked_dish c
                         WHERE c.dish_id = t.dish_id AND c.cooked_at >= ?
                         ORDER BY c.cooked_at DESC LIMIT 1) latest
                 ORDER BY t.cooks DESC, t.last_at DESC
                """, (rs, i) -> new TrendingDish(rs.getString("dish_id"), rs.getString("dish_name"),
                        rs.getString("dish_json"), rs.getInt("cooks")),
                Timestamp.from(since), limit, Timestamp.from(since));
    }
}
