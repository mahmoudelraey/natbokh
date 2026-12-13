package sa.natbokh.api.rating.model;

import java.time.Instant;

/** One rating. {@code name}: the account's name, null for people not logged in. */
public record Rating(long id, String dishId, String dishName, int stars, String comment, String name,
                     Instant createdAt) {
}
