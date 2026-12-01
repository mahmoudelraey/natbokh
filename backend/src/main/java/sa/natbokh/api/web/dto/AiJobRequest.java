package sa.natbokh.api.web.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.domain.Mood;
import sa.natbokh.api.web.dto.Dtos.SuggestionRequest;

import java.util.List;

/**
 * Body of POST /api/v1/ai/jobs.
 *
 * @param exclude names already shown to the user ("اقتراحات أكتر"): the AI is asked for
 *                different dishes and these never come back in the answer
 */
public record AiJobRequest(
        @NotNull @Size(max = 100) List<String> ingredients,
        Mood mood,
        Meal meal,
        @Size(max = 60) List<@Size(max = 120) String> exclude) {

    public SuggestionRequest toSuggestionRequest() {
        return new SuggestionRequest(ingredients, mood, meal);
    }

    public List<String> excludeOrEmpty() {
        return exclude == null ? List.of() : exclude;
    }
}
