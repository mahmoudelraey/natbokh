package sa.natbokh.api.ai.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.time.Instant;

/** Requests/responses for saved AI dishes. */
public final class AiDtos {

    private AiDtos() {
    }

    /**
     * Sent by the app when the user leaves the cook screen of an AI dish.
     *
     * @param deviceId  anonymous id the app creates on first run
     * @param completed reached the last step
     * @param seconds   time spent in the cook screen
     * @param liked     "الأكلة نجحت معاك؟" 👍 = true, 👎 = false, null = skipped
     */
    public record FeedbackRequest(
            @NotBlank @Size(max = 64) String deviceId,
            boolean completed,
            @Min(0) int seconds,
            Boolean liked) {
    }

    public record FeedbackResult(AiDishStatus status, boolean counted, int completions, int likes, int dislikes) {
    }

    public record AdminAiDishDto(
            String id,
            String provider,
            AiDishStatus status,
            boolean adminLocked,
            int timesSuggested,
            int completions,
            int likes,
            int dislikes,
            Instant createdAt,
            DishDto dish,
            /** One of our own dishes has the same name (the app shows ours instead). */
            boolean inCatalog,
            /** The automatic check found it isn't an Egyptian home dish (so it was rejected). */
            boolean notEgyptian) {
    }

    /**
     * Body of POST /api/v1/ai/named-jobs: a recipe for a dish the user searched for and we don't have.
     * {@code meal}: the meal type chosen on Home (optional).
     */
    public record NamedJobRequest(@jakarta.validation.constraints.NotBlank
                                  @jakarta.validation.constraints.Size(max = 60) String name,
                                  sa.natbokh.api.catalog.model.Meal meal) {
    }

    public record AiDishStatusRequest(@NotNull AiDishStatus status) {
    }
}
