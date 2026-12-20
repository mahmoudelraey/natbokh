package sa.natbokh.api.user.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.user.model.CookedEntry;
import sa.natbokh.api.user.model.TrendingDish;
import sa.natbokh.api.user.model.UserAccount;
import sa.natbokh.api.user.service.GoogleTokens;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

@Repository
public class JdbcUserRepository implements UserRepository {

    private static final RowMapper<UserAccount> USER = (rs, i) ->
            new UserAccount(rs.getLong("id"), rs.getString("phone"), rs.getString("name"),
                    rs.getString("email"), rs.getString("photo_url"), rs.getString("google_sub"));

    private static final String COLUMNS = "id, phone, name, email, photo_url, google_sub";

    private static final RowMapper<CookedEntry> COOKED = (rs, i) -> new CookedEntry(
            rs.getLong("id"), rs.getString("dish_id"), rs.getString("dish_name"),
            rs.getString("dish_json"), rs.getTimestamp("cooked_at").toInstant());

    private final JdbcTemplate jdbc;

    public JdbcUserRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public UserAccount upsertGoogle(GoogleTokens.GoogleUser g) {
        return jdbc.queryForObject("""
                INSERT INTO app_user (google_sub, email, name, photo_url)
                VALUES (?, cast(? as varchar), cast(? as varchar), cast(? as varchar))
                ON CONFLICT (google_sub) DO UPDATE
                   SET email = COALESCE(EXCLUDED.email, app_user.email),
                       name = COALESCE(app_user.name, EXCLUDED.name),
                       photo_url = COALESCE(EXCLUDED.photo_url, app_user.photo_url),
                       last_login = now()
                RETURNING """ + " " + COLUMNS, USER, g.sub(), g.email(), g.name(), g.photoUrl());
    }

    @Override
    public Optional<UserAccount> userByGoogleSub(String googleSub) {
        return jdbc.query("SELECT " + COLUMNS + " FROM app_user WHERE google_sub = ?", USER, googleSub)
                .stream().findFirst();
    }

    @Override
    public UserAccount linkGoogle(long userId, GoogleTokens.GoogleUser g) {
        return jdbc.queryForObject("""
                UPDATE app_user
                   SET google_sub = ?, email = cast(? as varchar),
                       name = COALESCE(name, cast(? as varchar)),
                       photo_url = cast(? as varchar), last_login = now()
                 WHERE id = ?
                RETURNING """ + " " + COLUMNS, USER, g.sub(), g.email(), g.name(), g.photoUrl(), userId);
    }

    @Override
    @Transactional
    public void mergeInto(long fromUserId, long toUserId) {
        jdbc.update("UPDATE cooked_dish SET user_id = ? WHERE user_id = ?", toUserId, fromUserId);
        jdbc.update("DELETE FROM app_user WHERE id = ?", fromUserId);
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
                RETURNING u.id, u.phone, u.name, u.email, u.photo_url, u.google_sub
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
        // Everyone who cooked today: accounts ("u…") and anonymous phones ("d…").
        return jdbc.query("""
                WITH cooks AS (
                        SELECT 'u' || user_id AS who, dish_id, dish_name, dish_json, cooked_at
                          FROM cooked_dish WHERE cooked_at >= ?
                        UNION ALL
                        SELECT 'd' || device_id, dish_id, dish_name, dish_json, cooked_at
                          FROM anonymous_cook WHERE cooked_at >= ?)
                SELECT t.dish_id, t.cooks, latest.dish_name, latest.dish_json
                  FROM (SELECT dish_id, COUNT(DISTINCT who) AS cooks, MAX(cooked_at) AS last_at
                          FROM cooks
                         GROUP BY dish_id
                         ORDER BY cooks DESC, last_at DESC
                         LIMIT ?) t
                  CROSS JOIN LATERAL (
                        SELECT dish_name, dish_json FROM cooks c
                         WHERE c.dish_id = t.dish_id
                         ORDER BY c.cooked_at DESC LIMIT 1) latest
                 ORDER BY t.cooks DESC, t.last_at DESC
                """, (rs, i) -> new TrendingDish(rs.getString("dish_id"), rs.getString("dish_name"),
                        rs.getString("dish_json"), rs.getInt("cooks")),
                Timestamp.from(since), Timestamp.from(since), limit);
    }

    @Override
    public boolean addAnonymousCook(String deviceId, String dishId, java.time.LocalDate day, String dishName,
                                    String dishJson, String ip, Instant cookedAt) {
        return jdbc.update("""
                INSERT INTO anonymous_cook (device_id, dish_id, cook_day, dish_name, dish_json, ip, cooked_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (device_id, dish_id, cook_day) DO NOTHING
                """, deviceId, dishId, java.sql.Date.valueOf(day), dishName, dishJson, ip,
                Timestamp.from(cookedAt)) > 0;
    }

    @Override
    public int anonymousCooksFrom(String ip, java.time.LocalDate day) {
        Integer n = jdbc.queryForObject("SELECT COUNT(*) FROM anonymous_cook WHERE ip = ? AND cook_day = ?",
                Integer.class, ip, java.sql.Date.valueOf(day));
        return n == null ? 0 : n;
    }
}
