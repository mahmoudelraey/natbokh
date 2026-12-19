package sa.natbokh.api.catalog.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Request/response shapes for /api/v1/admin/** (the admin web app). */
public final class AdminCatalogDtos {

    public static final String HEX_COLOR = "^#[0-9A-Fa-f]{6}$";
    public static final String SLUG = "^[a-z0-9]+(-[a-z0-9]+)*$";

    private AdminCatalogDtos() {
    }

    public record AdminIngredientDto(
            Long id,
            String name,
            String emoji,
            boolean staple,
            boolean selectable,
            int sortOrder,
            List<String> aliases,
            long usedInDishes,
            String category,
            String image) {
    }

    public record IngredientRequest(
            @NotBlank @Size(max = 60) String name,
            @Size(max = 16) String emoji,
            boolean staple,
            boolean selectable,
            @Min(0) @Max(100_000) int sortOrder,
            @Size(max = 20) List<@NotBlank @Size(max = 60) String> aliases,
            @Pattern(regexp = CATEGORIES, message = "قسم غير معروف") String category,
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String image) {
    }

    /** An uploaded photo (/api/v1/images/…) or a picture bundled in the app (assets/…); empty = none. */
    public static final String IMAGE = "^$|^/api/v1/images/(library/)?[A-Za-z0-9._-]+$|^assets/[A-Za-z0-9._/-]+$";

    /** {@code image} null or empty removes the category's picture. */
    public record CategoryImageRequest(
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String image) {
    }

    public record DishImagesRequest(
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String cardImage,
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String heroImage) {
    }

    /** Ingredient groups (see V4__ingredient_categories.sql). Empty/null = no group (staples). */
    public static final String CATEGORIES = "^$|VEGETABLES|PROTEIN|DAIRY|STARCHES|LEGUMES|SPICES";

    public record IngredientLine(
            @NotBlank @Size(max = 60) String name,
            @NotNull @Positive BigDecimal qty,
            @NotBlank @Size(max = 30) String unit) {
    }

    public record StepLine(
            @NotBlank @Size(max = 500) String text,
            @Min(0) @Max(86_400) int seconds,
            @Size(max = 20) List<@NotBlank String> uses) {
    }

    /** {@code id}: leave it out for a new dish, the server makes one (it never changes). */
    public record DishRequest(
            @Size(max = 60) @Pattern(regexp = SLUG,
                    message = "lowercase English letters, digits and dashes, e.g. chicken-kabsa") String id,
            @NotBlank @Size(max = 120) String name,
            @Size(max = 160) String subtitle,
            @Min(1) @Max(1440) int minutes,
            @NotBlank @Size(max = 40) String level,
            @Min(1) @Max(50) int baseServings,
            Set<Mood> moods,
            @NotEmpty Set<Meal> meals,
            @NotBlank @Pattern(regexp = HEX_COLOR) String cardColor,
            @NotBlank @Pattern(regexp = HEX_COLOR) String baseColor,
            @NotBlank @Pattern(regexp = HEX_COLOR) String toppingColor,
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String cardImage,
            @Size(max = 255) @Pattern(regexp = IMAGE, message = "عنوان الصورة مش صحيح") String heroImage,
            boolean active,
            @NotEmpty @Size(max = 40) List<@Valid IngredientLine> ingredients,
            @NotEmpty @Size(max = 40) List<@Valid StepLine> steps,
            /** Other names (طعمية: فلافل); null keeps them as they are. */
            @Size(max = 30) List<@Size(max = 120) String> aliases) {
    }

    public record ActiveRequest(boolean active) {
    }

    public record StatsDto(
            long dishes,
            long activeDishes,
            long ingredients,
            Map<Meal, Long> activeDishesPerMeal) {
    }
}
