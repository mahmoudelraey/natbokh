package sa.natbokh.api.suggestion.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;

import java.util.List;

/** "اقترحلي أكلة": what the app sends and the dishes it gets back. */
public final class SuggestionDtos {

    private SuggestionDtos() {
    }

    public record SuggestionRequest(
            @NotNull @Size(max = 100) List<String> ingredients,
            Mood mood,
            Meal meal) {
    }

    public record SuggestionDto(DishDto dish, List<String> missing, int percent) {
    }
}
