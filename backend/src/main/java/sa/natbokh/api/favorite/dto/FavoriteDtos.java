package sa.natbokh.api.favorite.dto;

import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.time.Instant;

/** "المفضلة" request and response shapes. */
public final class FavoriteDtos {

    private FavoriteDtos() {
    }

    /** {@code dish}: only needed for an AI dish the server didn't save. */
    public record FavoriteRequest(DishDto dish) {
    }

    /** A favorite with the recipe to open. */
    public record FavoriteDish(DishDto dish, Instant addedAt) {
    }
}
