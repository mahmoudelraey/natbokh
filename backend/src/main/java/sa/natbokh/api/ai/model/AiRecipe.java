package sa.natbokh.api.ai.model;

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

    /**
     * @param meal   full-meal mode only: which meal (1, 2, 3…) this dish belongs to
     * @param course full-meal mode only: شوربة، طبق رئيسي، طبق جانبي، سلطة، نشويات، حلو
     */
    public record Dish(
            String name,
            String subtitle,
            Integer minutes,
            String level,
            Integer servings,
            List<Ingredient> ingredients,
            List<Step> steps,
            Integer meal,
            String course,
            String english) {

        /** A single dish (not part of a full meal). */
        public Dish(String name, String subtitle, Integer minutes, String level, Integer servings,
                    List<Ingredient> ingredients, List<Step> steps) {
            this(name, subtitle, minutes, level, servings, ingredients, steps, null, null, null);
        }

        public Dish(String name, String subtitle, Integer minutes, String level, Integer servings,
                    List<Ingredient> ingredients, List<Step> steps, Integer meal, String course) {
            this(name, subtitle, minutes, level, servings, ingredients, steps, meal, course, null);
        }
    }

    public record Ingredient(String name, Double qty, String unit) {
    }

    public record Step(String text, Double minutes) {
    }

    /** JSON schema for Ollama's "format" field. */
    public static Map<String, Object> schema() {
        return schema(false);
    }

    /** Full meals ("اقترح منيو كامل"): every dish also says its meal number and course. */
    public static Map<String, Object> comboSchema() {
        return schema(true);
    }

    private static Map<String, Object> schema(boolean combo) {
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

        Map<String, Object> properties = new java.util.LinkedHashMap<>(Map.of(
                "name", Map.of("type", "string"),
                "subtitle", Map.of("type", "string"),
                "minutes", Map.of("type", "integer"),
                "level", Map.of("type", "string",
                        "enum", List.of("سهلة جدًا", "سهلة", "متوسطة", "صعبة")),
                "servings", Map.of("type", "integer"),
                "ingredients", Map.of("type", "array", "items", ingredient),
                "steps", Map.of("type", "array", "items", step)));
        // The dish's usual English name, used to find a photo of it (Pexels search is English).
        properties.put("english", Map.of("type", "string",
                "description", "Common English name of the dish, e.g. Koshari, Stuffed grape leaves"));
        List<String> required = new java.util.ArrayList<>(
                List.of("name", "english", "subtitle", "minutes", "level", "servings", "ingredients", "steps"));
        if (combo) {
            properties.put("meal", Map.of("type", "integer"));
            properties.put("course", Map.of("type", "string"));
            required.add("meal");
            required.add("course");
        }
        Map<String, Object> dish = Map.of(
                "type", "object",
                "properties", properties,
                "required", required);

        return Map.of(
                "type", "object",
                "properties", Map.of("dishes", Map.of("type", "array", "items", dish)),
                "required", List.of("dishes"));
    }
}
