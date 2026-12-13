package sa.natbokh.api.user.model;

import java.time.Instant;

/** One dish the user finished cooking; {@code dishJson} is a copy of the recipe at that time. */
public record CookedEntry(long id, String dishId, String dishName, String dishJson, Instant cookedAt) {
}
