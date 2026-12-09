package sa.natbokh.api.web.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.domain.Mood;

import java.util.List;
import java.util.Set;

/** JSON shapes returned by the API. Field names match the Flutter models. */
public final class Dtos {

    private Dtos() {
    }

    public record IngredientDto(
            String name,
            String emoji,
            boolean staple,
            boolean selectable,
            List<String> aliases,
            String category,
            String image) {
    }

    /** Picture for an ingredient group tile on Home ({@code image} null = the app's own picture). */
    public record CategoryDto(String code, String image) {
    }

    public record DishIngredientDto(String name, double qty, String unit) {
    }

    public record CookStepDto(String text, int seconds, List<String> uses) {
    }

    public record DishDto(
            String id,
            String name,
            String subtitle,
            int minutes,
            String level,
            int baseServings,
            Set<Mood> moods,
            Set<Meal> meals,
            String cardColor,
            String baseColor,
            String toppingColor,
            String cardImage,
            String heroImage,
            List<DishIngredientDto> ingredients,
            List<CookStepDto> steps,
            boolean active) {
    }

    public record SuggestionRequest(
            @NotNull @Size(max = 100) List<String> ingredients,
            Mood mood,
            Meal meal) {
    }

    public record SuggestionDto(DishDto dish, List<String> missing, int percent) {
    }
}
