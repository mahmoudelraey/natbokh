package sa.natbokh.api.rating.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.time.Instant;
import java.util.List;

/** "قيّم الأكلة" request and response shapes. */
public final class RatingDtos {

    private RatingDtos() {
    }

    /** {@code dish}: only needed for an AI dish the server didn't save. */
    public record RateRequest(@Min(1) @Max(5) int stars, @Size(max = 600) String comment, DishDto dish) {
    }

    /** What the recipe page shows: average, how many, newest comments. */
    public record Ratings(double average, int count, List<Review> reviews) {
    }

    public record Review(String name, int stars, String comment, Instant at) {
    }
}
