package sa.natbokh.api.search.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.CatalogService;
import sa.natbokh.api.common.text.DishNames;

import java.time.Instant;
import java.util.List;

/**
 * Searches in the app that found nothing, counted by their words only (no device, no user).
 * The admin sees the most searched ones to know which recipes to add next.
 */
@Service
public class SearchMissService {

    private static final Logger log = LoggerFactory.getLogger(SearchMissService.class);

    /** Enough for every real search; stops random text from growing the table forever. */
    private static final int MAX_ROWS = 5000;

    public record SearchMiss(String key, String query, int times, Instant firstAt, Instant lastAt) {
    }

    private final JdbcTemplate jdbc;
    private final CatalogService catalog;

    public SearchMissService(JdbcTemplate jdbc, CatalogService catalog) {
        this.jdbc = jdbc;
        this.catalog = catalog;
    }

    /** Counts one search that found nothing. Too short, too long or now found: ignored. */
    public void record(String query) {
        String q = query == null ? "" : query.strip().replaceAll("\\s+", " ");
        String key = DishNames.key(q);
        if (q.length() < 2 || q.length() > 40 || key.length() < 2 || key.length() > 80) {
            return;
        }
        try {
            int updated = jdbc.update(
                    "update search_miss set times = times + 1, query = ?, last_at = now() where query_key = ?",
                    q, key);
            if (updated > 0) {
                return;
            }
            Integer rows = jdbc.queryForObject("select count(*) from search_miss", Integer.class);
            if (rows != null && rows >= MAX_ROWS) {
                return;
            }
            jdbc.update("""
                    insert into search_miss (query_key, query) values (?, ?)
                    on conflict (query_key) do update set times = search_miss.times + 1, last_at = now()
                    """, key, q);
        } catch (RuntimeException e) {
            log.warn("Could not count a search miss: {}", e.toString());
        }
    }

    /** Most searched first, without searches that now find one of our dishes. */
    public List<SearchMiss> top(int limit) {
        DishNames.Index<DishDto> ours = DishNames.index(catalog.listDishes());
        return jdbc.query("""
                        select query_key, query, times, first_at, last_at from search_miss
                        order by times desc, last_at desc
                        limit ?
                        """,
                        (rs, n) -> new SearchMiss(rs.getString("query_key"), rs.getString("query"),
                                rs.getInt("times"), rs.getTimestamp("first_at").toInstant(),
                                rs.getTimestamp("last_at").toInstant()),
                        Math.max(1, Math.min(limit, 500)) + 100).stream()
                .filter(m -> !ours.has(m.query()))
                .limit(Math.max(1, Math.min(limit, 500)))
                .toList();
    }

    /** The admin dealt with it (added the recipe, or it's not a dish). */
    public boolean dismiss(String key) {
        return jdbc.update("delete from search_miss where query_key = ?", key) > 0;
    }
}
