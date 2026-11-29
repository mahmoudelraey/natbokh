package sa.natbokh.api.ai;

import java.util.List;
import java.util.Map;

/**
 * What we ask the model to return, plus the JSON schema Ollama enforces.
 * Field names are kept short and English so small models follow them reliably.
 */
public final class AiRecipe {

    private AiRecipe() {
    }

    public record Response(List<Dish> dishes) {
    }

    public record Dish(
            String name,
            String subtitle,
            Integer minutes,
            String level,
            Integer servings,
            List<Ingredient> ingredients,
            List<Step> steps) {
    }

    public record Ingredient(String name, Double qty, String unit) {
    }

    public record Step(String text, Double minutes) {
    }

    /** JSON schema for Ollama's "format" field. */
    public static Map<String, Object> schema() {
        Map<String, Object> ingredient = Map.of(
                "type", "object",
                "properties", Map.of(
                        "name", Map.of("type", "string"),
                        "qty", Map.of("type", "number"),
                        "unit", Map.of("type", "string")),
                "required", List.of("name", "qty", "unit"));

        Map<String, Object> step = Map.of(
                "type", "object",
                "properties", Map.of(
                        "text", Map.of("type", "string"),
                        "minutes", Map.of("type", "number")),
                "required", List.of("text", "minutes"));

        Map<String, Object> dish = Map.of(
                "type", "object",
                "properties", Map.of(
                        "name", Map.of("type", "string"),
                        "subtitle", Map.of("type", "string"),
                        "minutes", Map.of("type", "integer"),
                        "level", Map.of("type", "string",
                                "enum", List.of("سهلة جدًا", "سهلة", "متوسطة", "صعبة")),
                        "servings", Map.of("type", "integer"),
                        "ingredients", Map.of("type", "array", "items", ingredient),
                        "steps", Map.of("type", "array", "items", step)),
                "required", List.of("name", "subtitle", "minutes", "level", "servings", "ingredients", "steps"));

        return Map.of(
                "type", "object",
                "properties", Map.of("dishes", Map.of("type", "array", "items", dish)),
                "required", List.of("dishes"));
    }
}
