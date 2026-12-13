package sa.natbokh.api.user.model;

/**
 * A dish many people cooked today. {@code cooks} counts each user once;
 * {@code dishJson} is the newest recipe copy, used when the dish is no longer in the catalog.
 */
public record TrendingDish(String dishId, String dishName, String dishJson, int cooks) {
}
