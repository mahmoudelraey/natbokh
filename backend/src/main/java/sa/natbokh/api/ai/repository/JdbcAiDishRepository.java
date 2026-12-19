package sa.natbokh.api.ai.repository;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.model.AiJob;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.ImageCredit;
import sa.natbokh.api.catalog.model.Meal;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.util.List;
import java.util.Optional;
import java.util.stream.Collectors;

/** Postgres implementation (plain SQL; the dish itself is stored as JSONB). */
@Repository
public class JdbcAiDishRepository implements AiDishRepository {

    private final JdbcTemplate jdbc;
    private final ObjectMapper json;

    public JdbcAiDishRepository(JdbcTemplate jdbc, ObjectMapper json) {
        this.jdbc = jdbc;
        this.json = json;
    }

    @Override
    public StoredDish save(String provider, String cuisine, DishDto dish) {
        String meals = dish.meals() == null ? ""
                : dish.meals().stream().map(Enum::name).sorted().collect(Collectors.joining(","));
        // On a duplicate name: count it and return the dish we already have.
        return jdbc.queryForObject("""
                        insert into ai_dish (id, name, name_key, provider, meals, cuisine, payload, photo_status)
                        values (?, ?, ?, ?, ?, ?, cast(? as jsonb), ?)
                        on conflict (name_key) do update
                            set times_suggested = ai_dish.times_suggested + 1,
                                payload = case
                                    when ai_dish.payload->>'nameEn' is null
                                         and excluded.payload->>'nameEn' is not null
                                    then jsonb_set(ai_dish.payload, '{nameEn}', excluded.payload->'nameEn')
                                    else ai_dish.payload end,
                                updated_at = now()
                        returning id, provider, status, payload::text
                        """,
                storedMapper(),
                dish.id(), truncate(dish.name(), 160), truncate(AiJob.normalize(dish.name()), 160),
                provider, meals, cuisine, write(dish),
                dish.cardImage() == null && dish.heroImage() == null ? "PENDING" : "FOUND");
    }

    @Override
    public List<StoredDish> findReusable(Meal meal, String cuisine, int limit) {
        return jdbc.query("""
                        select id, provider, status, payload::text from ai_dish
                        where status in ('PENDING', 'TRUSTED')
                          and cuisine = ?
                          and (cast(? as varchar) is null or meals = '' or position(cast(? as varchar) in meals) > 0)
                        order by (status = 'TRUSTED') desc, completions desc, times_suggested desc, created_at desc
                        limit ?
                        """,
                storedMapper(),
                cuisine, meal == null ? null : meal.name(), meal == null ? "" : meal.name(), limit);
    }

    @Override
    public List<DishDto> findTrusted() {
        return jdbc.query(
                "select id, provider, status, payload::text from ai_dish where status = 'TRUSTED' order by name",
                storedMapper()).stream().map(StoredDish::dish).toList();
    }

    @Override
    public Optional<StoredDish> find(String id) {
        return jdbc.query("select id, provider, status, payload::text from ai_dish where id = ?",
                storedMapper(), id).stream().findFirst();
    }

    @Override
    public Counts recordFeedback(String dishId, String deviceId, boolean completed, int seconds, boolean valid,
                                 Boolean liked) {
        // A device can send feedback more than once: keep the best completion and the latest vote.
        jdbc.update("""
                        insert into ai_dish_feedback (dish_id, device_id, completed, seconds, valid, liked)
                        values (?, ?, ?, ?, ?, ?)
                        on conflict (dish_id, device_id) do update set
                            completed  = ai_dish_feedback.completed or excluded.completed,
                            seconds    = greatest(ai_dish_feedback.seconds, excluded.seconds),
                            valid      = ai_dish_feedback.valid or excluded.valid,
                            liked      = coalesce(excluded.liked, ai_dish_feedback.liked),
                            updated_at = now()
                        """,
                dishId, deviceId, completed, seconds, valid, liked);

        return jdbc.queryForObject("""
                        update ai_dish d set
                            completions = (select count(*) from ai_dish_feedback f where f.dish_id = d.id and f.valid),
                            likes       = (select count(*) from ai_dish_feedback f where f.dish_id = d.id and f.liked),
                            dislikes    = (select count(*) from ai_dish_feedback f where f.dish_id = d.id and not f.liked),
                            updated_at  = now()
                        where d.id = ?
                        returning status, admin_locked, completions, likes, dislikes
                        """,
                (rs, n) -> new Counts(AiDishStatus.valueOf(rs.getString("status")), rs.getBoolean("admin_locked"),
                        rs.getInt("completions"), rs.getInt("likes"), rs.getInt("dislikes")),
                dishId);
    }

    @Override
    public void setStatus(String id, AiDishStatus status, boolean adminLocked) {
        jdbc.update("update ai_dish set status = ?, admin_locked = ?, updated_at = now() where id = ?",
                status.name(), adminLocked, id);
    }

    @Override
    public List<AdminRow> listForAdmin(AiDishStatus status) {
        return jdbc.query("""
                        select id, provider, status, admin_locked, times_suggested, completions, likes, dislikes,
                               created_at, payload::text, not_egyptian
                        from ai_dish
                        where (cast(? as varchar) is null or status = cast(? as varchar))
                        order by (status = 'PENDING') desc, completions desc, times_suggested desc, created_at desc
                        limit 500
                        """,
                (rs, n) -> new AdminRow(
                        rs.getString("id"),
                        rs.getString("provider"),
                        AiDishStatus.valueOf(rs.getString("status")),
                        rs.getBoolean("admin_locked"),
                        rs.getInt("times_suggested"),
                        rs.getInt("completions"),
                        rs.getInt("likes"),
                        rs.getInt("dislikes"),
                        toInstant(rs.getTimestamp("created_at")),
                        read(rs.getString("payload")),
                        rs.getBoolean("not_egyptian")),
                status == null ? null : status.name(), status == null ? null : status.name());
    }

    @Override
    public Optional<StoredDish> findByNameKey(String nameKey) {
        return jdbc.query("select id, provider, status, payload::text from ai_dish where name_key = ?",
                storedMapper(), nameKey).stream().findFirst();
    }

    @Override
    public java.util.Set<String> savedNameKeys(java.util.Collection<String> nameKeys) {
        if (nameKeys.isEmpty()) {
            return java.util.Set.of();
        }
        String marks = String.join(",", java.util.Collections.nCopies(nameKeys.size(), "?"));
        return new java.util.HashSet<>(jdbc.queryForList(
                "select name_key from ai_dish where name_key in (" + marks + ")", String.class,
                nameKeys.toArray()));
    }

    @Override
    public void markNotEgyptian(String id) {
        jdbc.update("""
                update ai_dish set status = 'REJECTED', not_egyptian = true, updated_at = now()
                where id = ? and not admin_locked
                """, id);
    }

    @Override
    public boolean delete(String id) {
        return jdbc.update("delete from ai_dish where id = ?", id) > 0;
    }

    @Override
    public void setImages(String id, String cardImage, String heroImage) {
        jdbc.update("""
                update ai_dish
                   set payload = jsonb_set(jsonb_set(payload,
                                 '{cardImage}', coalesce(to_jsonb(cast(? as text)), 'null'::jsonb)),
                                 '{heroImage}', coalesce(to_jsonb(cast(? as text)), 'null'::jsonb))
                                 - 'imageCredit',
                       photo_status = 'FOUND',
                       updated_at = now()
                 where id = ?
                """, cardImage, heroImage, id);
    }

    @Override
    public List<PhotoTodo> needingPhoto(int limit) {
        return jdbc.query("""
                select id, payload->>'nameEn' from ai_dish
                 where photo_status = 'PENDING' and status in ('PENDING', 'TRUSTED')
                   and payload->>'nameEn' is not null
                   and payload->>'cardImage' is null and payload->>'heroImage' is null
                 order by created_at
                 limit ?
                """, (rs, i) -> new PhotoTodo(rs.getString(1), rs.getString(2)), limit);
    }

    @Override
    public void setPhoto(String id, String image, ImageCredit credit) {
        jdbc.update("""
                update ai_dish
                   set payload = payload || jsonb_build_object('cardImage', cast(? as text),
                                                               'heroImage', cast(? as text),
                                                               'imageCredit', cast(? as jsonb)),
                       photo_status = 'FOUND',
                       updated_at = now()
                 where id = ?
                """, image, image, writeJson(credit), id);
    }

    @Override
    public List<LibraryTodo> withoutPhoto() {
        return jdbc.query("""
                select id, name, payload->>'nameEn' from ai_dish
                 where photo_status <> 'FOUND' and status <> 'REJECTED'
                   and payload->>'cardImage' is null and payload->>'heroImage' is null
                """, (rs, i) -> new LibraryTodo(rs.getString(1), rs.getString(2), rs.getString(3)));
    }

    @Override
    public void markNoPhoto(String id) {
        jdbc.update("update ai_dish set photo_status = 'NOT_FOUND', updated_at = now() where id = ?", id);
    }

    @Override
    public List<NameTodo> needingEnglishName(int limit) {
        return jdbc.query("""
                select id, name from ai_dish
                 where photo_status = 'PENDING' and status in ('PENDING', 'TRUSTED')
                   and payload->>'nameEn' is null
                 order by times_suggested desc, created_at
                 limit ?
                """, (rs, i) -> new NameTodo(rs.getString(1), rs.getString(2)), limit);
    }

    @Override
    public void setEnglishName(String id, String nameEn) {
        jdbc.update("""
                update ai_dish set payload = jsonb_set(payload, '{nameEn}', to_jsonb(cast(? as text))),
                                   updated_at = now()
                 where id = ?
                """, nameEn, id);
    }

    private String writeJson(Object value) {
        try {
            return json.writeValueAsString(value);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException(e);
        }
    }

    private RowMapper<StoredDish> storedMapper() {
        return (ResultSet rs, int n) -> new StoredDish(
                rs.getString(1), rs.getString(2), AiDishStatus.valueOf(rs.getString(3)), read(rs.getString(4)));
    }

    private String write(DishDto dish) {
        try {
            return json.writeValueAsString(dish);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Cannot serialize dish " + dish.id(), e);
        }
    }

    private DishDto read(String payload) {
        try {
            return json.readValue(payload, DishDto.class);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Broken ai_dish payload", e);
        }
    }

    private static java.time.Instant toInstant(Timestamp t) throws SQLException {
        return t == null ? null : t.toInstant();
    }

    private static String truncate(String s, int max) {
        return s == null || s.length() <= max ? s : s.substring(0, max);
    }
}
