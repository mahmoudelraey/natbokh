package sa.natbokh.api.ai.service;

import org.junit.jupiter.api.Test;
import sa.natbokh.api.ai.model.AiRecipe;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.IngredientDto;
import sa.natbokh.api.catalog.model.Dish;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;

class AiDishMapperTest {

    private final AiDishMapper mapper = new AiDishMapper(List.of(
            new IngredientDto("فراخ", "🍗", false, true, List.of("دجاج"), null, null),
            new IngredientDto("بصل", "🧅", false, true, List.of(), null, null),
            new IngredientDto("رز", "🍚", false, true, List.of("أرز"), null, null),
            new IngredientDto("طماطم", "🍅", false, true, List.of("بندورة"), null, null),
            new IngredientDto("زيت", null, true, false, List.of(), null, null),
            new IngredientDto("ملح", null, true, false, List.of(), null, null)));

    @Test
    void mapsSpellingsToCatalogNames() {
        assertEquals("فراخ", mapper.canonical("دجاج"));
        assertEquals("بصل", mapper.canonical("بصلة كبيرة"));
        assertEquals("رز", mapper.canonical("الأرز"));
        assertEquals("باذنجان", mapper.canonical(" باذنجان "));
    }

    @Test
    void cleansUpMessyModelOutput() {
        List<AiRecipe.Dish> raw = List.of(
                new AiRecipe.Dish("مقلوبة دجاج", "طبق شامي", -5, "متوسطة", null,
                        List.of(new AiRecipe.Ingredient("دجاج", 1.0, "كيلو"),
                                new AiRecipe.Ingredient("أرز", 3.0, "كوب"),
                                new AiRecipe.Ingredient("باذنجان", 2.0, "حبة"),
                                new AiRecipe.Ingredient("زيت", null, ""),
                                new AiRecipe.Ingredient("فراخ", 9.0, "كيلو")),
                        List.of(new AiRecipe.Step("حمّر الدجاج في الزيت", 8.5),
                                new AiRecipe.Step("  ", 1.0),
                                new AiRecipe.Step("ضيف الأرز والمية", -3.0))),
                // duplicate name -> dropped
                new AiRecipe.Dish("مقلوبة دجاج", "تكرار", 30, "سهلة", 4,
                        List.of(new AiRecipe.Ingredient("رز", 1.0, "كوب")),
                        List.of(new AiRecipe.Step("x", 1.0))),
                // no steps -> dropped
                new AiRecipe.Dish("أكلة بلا خطوات", "", 20, "سهلة", 2,
                        List.of(new AiRecipe.Ingredient("رز", 1.0, "كوب")), List.of()),
                new AiRecipe.Dish("شوربة طماطم", null, 20, null, 2,
                        List.of(new AiRecipe.Ingredient("طماطم", 4.0, "حبة"),
                                new AiRecipe.Ingredient("بصل", 1.0, "حبة")),
                        List.of(new AiRecipe.Step("اسلق الطماطم مع البصل", 15.0))));

        List<SuggestionDto> out = mapper.toSuggestions(
                raw, Set.of("فراخ", "رز", "بصل", "طماطم"), Mood.FAMILY, Meal.LUNCH, "abc");

        assertEquals(2, out.size());

        DishDto d = out.get(0).dish();
        assertEquals("ai-abc-1", d.id());
        assertEquals(List.of("فراخ", "رز", "باذنجان", "زيت"),
                d.ingredients().stream().map(DishIngredientDto::name).toList());
        assertEquals(List.of("باذنجان"), out.get(0).missing()); // زيت is a staple
        assertEquals(75, out.get(0).percent());
        assertEquals(5, d.minutes());
        assertEquals(4, d.baseServings());
        assertEquals(2, d.steps().size());
        assertEquals(510, d.steps().get(0).seconds());
        assertEquals(0, d.steps().get(1).seconds());
        assertEquals(List.of("فراخ", "زيت"), d.steps().get(0).uses());
        assertEquals(List.of("رز"), d.steps().get(1).uses());
        assertEquals(Set.of(Meal.LUNCH), d.meals());

        DishDto soup = out.get(1).dish();
        assertEquals("اقتراح المساعد الذكي", soup.subtitle());
        assertEquals("سهلة", soup.level());
        assertEquals(100, out.get(1).percent());
    }
}
