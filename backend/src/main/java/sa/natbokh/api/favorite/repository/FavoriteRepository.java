package sa.natbokh.api.favorite.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import sa.natbokh.api.favorite.model.Favorite;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;

/** "المفضلة" on the account (table favorite_dish). */
@Repository
public class FavoriteRepository {

    private final JdbcTemplate jdbc;

    public FavoriteRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<Favorite> favorites(long userId, int limit) {
        return jdbc.query("""
                SELECT dish_id, dish_name, dish_json, added_at FROM favorite_dish
                 WHERE user_id = ? ORDER BY added_at DESC LIMIT ?
                """, (rs, i) -> new Favorite(rs.getString("dish_id"), rs.getString("dish_name"),
                rs.getString("dish_json"), rs.getTimestamp("added_at").toInstant()), userId, limit);
    }

    public int count(long userId) {
        Integer n = jdbc.queryForObject("SELECT COUNT(*) FROM favorite_dish WHERE user_id = ?", Integer.class, userId);
        return n == null ? 0 : n;
    }

    /** Adds it, or refreshes the copy (keeps the date it was first added). */
    public void add(long userId, String dishId, String dishName, String dishJson, Instant at) {
        jdbc.update("""
                INSERT INTO favorite_dish (user_id, dish_id, dish_name, dish_json, added_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT (user_id, dish_id) DO UPDATE
                   SET dish_name = EXCLUDED.dish_name, dish_json = EXCLUDED.dish_json
                """, userId, dishId, dishName, dishJson, Timestamp.from(at));
    }

    public void remove(long userId, String dishId) {
        jdbc.update("DELETE FROM favorite_dish WHERE user_id = ? AND dish_id = ?", userId, dishId);
    }
}
