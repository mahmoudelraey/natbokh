package sa.natbokh.api.ai.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionRequest;

import java.util.List;

/**
 * Body of POST /api/v1/ai/jobs.
 *
 * @param exclude names already shown to the user ("اقتراحات أكتر"): the AI is asked for
 *                different dishes and these never come back in the answer
 * @param combo   "اقترح منيو كامل": full meals of 2–3 dishes instead of single dishes
 */
public record AiJobRequest(
        @NotNull @Size(max = 100) List<String> ingredients,
        Mood mood,
        Meal meal,
        @Size(max = 60) List<@Size(max = 120) String> exclude,
        Boolean combo) {

    public boolean isCombo() {
        return Boolean.TRUE.equals(combo);
    }

    public SuggestionRequest toSuggestionRequest() {
        return new SuggestionRequest(ingredients, mood, meal);
    }

    public List<String> excludeOrEmpty() {
        return exclude == null ? List.of() : exclude;
    }
}
