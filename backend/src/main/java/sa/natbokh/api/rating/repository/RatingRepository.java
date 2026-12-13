package sa.natbokh.api.rating.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import sa.natbokh.api.rating.model.Rating;
import sa.natbokh.api.rating.model.RatingSummary;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;

/** Star ratings with comments (table dish_rating). */
@Repository
public class RatingRepository {

    private final JdbcTemplate jdbc;

    public RatingRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** One rating per phone per dish: rating again replaces the old one. */
    public void rate(String dishId, String dishName, String deviceId, Long userId, int stars, String comment,
                     String ip, Instant at) {
        jdbc.update("""
                INSERT INTO dish_rating (dish_id, dish_name, device_id, user_id, stars, comment, ip, created_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (device_id, dish_id) DO UPDATE
                   SET stars = EXCLUDED.stars, comment = EXCLUDED.comment, dish_name = EXCLUDED.dish_name,
                       user_id = COALESCE(EXCLUDED.user_id, dish_rating.user_id),
                       ip = EXCLUDED.ip, created_at = EXCLUDED.created_at
                """, dishId, dishName, deviceId, userId, stars, comment, ip, Timestamp.from(at));
    }

    public int countFrom(String ip, Instant since) {
        Integer n = jdbc.queryForObject("SELECT COUNT(*) FROM dish_rating WHERE ip = ? AND created_at >= ?",
                Integer.class, ip, Timestamp.from(since));
        return n == null ? 0 : n;
    }

    public RatingSummary summary(String dishId) {
        return jdbc.queryForObject("""
                SELECT COALESCE(AVG(stars), 0) AS average, COUNT(*) AS count FROM dish_rating WHERE dish_id = ?
                """, (rs, i) -> new RatingSummary(rs.getDouble("average"), rs.getInt("count")), dishId);
    }

    /** Newest ratings with a comment, for the recipe page. */
    public List<Rating> comments(String dishId, int limit) {
        return jdbc.query("""
                SELECT r.id, r.dish_id, r.dish_name, r.stars, r.comment, u.name, r.created_at
                  FROM dish_rating r LEFT JOIN app_user u ON u.id = r.user_id
                 WHERE r.dish_id = ? AND r.comment IS NOT NULL
                 ORDER BY r.created_at DESC LIMIT ?
                """, this::rating, dishId, limit);
    }

    /** Newest ratings for the admin (only those with a comment when {@code commentsOnly}). */
    public List<Rating> recent(boolean commentsOnly, int limit) {
        return jdbc.query("""
                SELECT r.id, r.dish_id, r.dish_name, r.stars, r.comment, u.name, r.created_at
                  FROM dish_rating r LEFT JOIN app_user u ON u.id = r.user_id
                 WHERE (NOT ? OR r.comment IS NOT NULL)
                 ORDER BY r.created_at DESC LIMIT ?
                """, this::rating, commentsOnly, limit);
    }

    public boolean delete(long id) {
        return jdbc.update("DELETE FROM dish_rating WHERE id = ?", id) > 0;
    }

    private Rating rating(ResultSet rs, int i) throws SQLException {
        return new Rating(rs.getLong("id"), rs.getString("dish_id"), rs.getString("dish_name"),
                rs.getInt("stars"), rs.getString("comment"), rs.getString("name"),
                rs.getTimestamp("created_at").toInstant());
    }
}
