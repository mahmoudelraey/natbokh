package sa.natbokh.api.catalog.dto;

import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;

import java.util.List;
import java.util.Set;

/** JSON shapes returned by the API. Field names match the Flutter models. */
public final class CatalogDtos {

    private CatalogDtos() {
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
            boolean active,
            String nameEn,
            ImageCredit imageCredit,
            /** Other names of our dish (طعمية: فلافل); empty for AI dishes. */
            List<String> aliases) {

        public DishDto {
            aliases = aliases == null ? List.of() : List.copyOf(aliases);
        }

        /** AI dishes: no other names. */
        public DishDto(String id, String name, String subtitle, int minutes, String level, int baseServings,
                       Set<Mood> moods, Set<Meal> meals, String cardColor, String baseColor, String toppingColor,
                       String cardImage, String heroImage, List<DishIngredientDto> ingredients,
                       List<CookStepDto> steps, boolean active, String nameEn, ImageCredit imageCredit) {
            this(id, name, subtitle, minutes, level, baseServings, moods, meals, cardColor, baseColor,
                    toppingColor, cardImage, heroImage, ingredients, steps, active, nameEn, imageCredit, List.of());
        }

        /** Catalog dishes: no English name, photos are our own. */
        public DishDto(String id, String name, String subtitle, int minutes, String level, int baseServings,
                       Set<Mood> moods, Set<Meal> meals, String cardColor, String baseColor, String toppingColor,
                       String cardImage, String heroImage, List<DishIngredientDto> ingredients,
                       List<CookStepDto> steps, boolean active) {
            this(id, name, subtitle, minutes, level, baseServings, moods, meals, cardColor, baseColor,
                    toppingColor, cardImage, heroImage, ingredients, steps, active, null, null, List.of());
        }
    }

    /**
     * Who took a photo that isn't ours (AI dishes: Pixabay). The app shows it on the recipe page:
     * "📷 {name} · {source}", opening {@code url}.
     */
    public record ImageCredit(String name, String url, String source) {
    }
}
