package sa.natbokh.api.favorite.model;

import java.time.Instant;

/** A saved favorite (with the recipe copy). */
public record Favorite(String dishId, String dishName, String dishJson, Instant addedAt) {
}
