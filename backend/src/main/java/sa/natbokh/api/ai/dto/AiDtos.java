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
            DishDto dish) {
    }

    public record AiDishStatusRequest(@NotNull AiDishStatus status) {
    }
}
