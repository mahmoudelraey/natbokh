package sa.natbokh.api.images.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/** Pictures of the ingredient group tiles on Home ("أقسام المكونات"). */
@Repository
public class CategoryImageRepository {

    /** In the order shown in the app. */
    public static final List<String> CODES = List.of("PROTEIN", "STARCHES", "LEGUMES", "VEGETABLES", "DAIRY", "SPICES");

    private final JdbcTemplate jdbc;

    public CategoryImageRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Every category, with null where no picture was uploaded. */
    public Map<String, String> all() {
        Map<String, String> out = new LinkedHashMap<>();
        CODES.forEach(c -> out.put(c, null));
        jdbc.query("SELECT code, image FROM category_image", rs -> {
            String code = rs.getString("code");
            String image = rs.getString("image");
            if (out.containsKey(code)) { // (computeIfPresent skips keys whose value is still null)
                out.put(code, image);
            }
        });
        return out;
    }

    public Optional<String> find(String code) {
        return jdbc.query("SELECT image FROM category_image WHERE code = ?",
                (rs, i) -> rs.getString("image"), code).stream().findFirst();
    }

    public void set(String code, String image) {
        if (image == null) {
            jdbc.update("DELETE FROM category_image WHERE code = ?", code);
        } else {
            jdbc.update("""
                    INSERT INTO category_image (code, image) VALUES (?, ?)
                    ON CONFLICT (code) DO UPDATE SET image = EXCLUDED.image, updated_at = now()
                    """, code, image);
        }
    }
}
