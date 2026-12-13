package sa.natbokh.api.suggestion.service;

import org.junit.jupiter.api.Test;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;
import sa.natbokh.api.suggestion.service.SuggestionRanker.Candidate;
import sa.natbokh.api.suggestion.service.SuggestionRanker.Ranked;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class SuggestionRankerTest {

    private static final Set<String> STAPLES = Set.of("زيت", "ملح", "مية");

    private static final Candidate KABSA = new Candidate("kabsa",
            List.of("فراخ", "رز", "بصل", "طماطم", "بهارات كبسة", "زيت"),
            Set.of(Mood.FAMILY), Set.of(Meal.LUNCH), 45);

    private static final Candidate SHAKSHUKA = new Candidate("shakshuka",
            List.of("بيض", "طماطم", "بصل", "فلفل رومي", "زيت"),
            Set.of(Mood.FAST, Mood.LIGHT), Set.of(Meal.BREAKFAST, Meal.DINNER), 15);

    private static final Candidate OMELETTE = new Candidate("potato-omelette",
            List.of("بيض", "بطاطس", "بصل", "زيت"),
            Set.of(Mood.FAST, Mood.LIGHT), Set.of(Meal.BREAKFAST, Meal.DINNER), 20);

    private static final List<Candidate> ALL = List.of(KABSA, SHAKSHUKA, OMELETTE);

    @Test
    void staplesAreNeverMissing() {
        List<Ranked> result = SuggestionRanker.rank(List.of(KABSA),
                Set.of("فراخ", "رز", "بصل", "طماطم"), STAPLES, null, null, 2);

        assertEquals(1, result.size());
        assertEquals(List.of("بهارات كبسة"), result.get(0).missing());
        assertEquals(83, result.get(0).percent());
    }

    @Test
    void filtersByMeal() {
        List<Ranked> result = SuggestionRanker.rank(ALL,
                Set.of("فراخ", "رز", "بصل", "طماطم", "بيض", "بطاطس"),
                STAPLES, null, Meal.BREAKFAST, 2);

        assertTrue(result.stream().noneMatch(r -> r.id().equals("kabsa")));
        assertEquals(2, result.size());
    }

    @Test
    void moodFirstThenFewestMissingThenFastest() {
        Set<String> have = Set.of("فراخ", "رز", "بصل", "طماطم", "بيض", "بطاطس");

        List<Ranked> family = SuggestionRanker.rank(ALL, have, STAPLES, Mood.FAMILY, null, 2);
        assertEquals("kabsa", family.get(0).id());

        // FAST: omelette (0 missing) before shakshuka (missing فلفل رومي)
        List<Ranked> fast = SuggestionRanker.rank(ALL, have, STAPLES, Mood.FAST, null, 2);
        assertEquals("potato-omelette", fast.get(0).id());
        assertEquals("shakshuka", fast.get(1).id());
    }

    @Test
    void dropsDishesMissingTooMuch() {
        List<Ranked> result = SuggestionRanker.rank(ALL, Set.of("زيت"), STAPLES, null, null, 2);
        assertTrue(result.isEmpty());
    }

    // --- uses what the user picked -------------------------------------------------------

    private static final Set<String> SPICES = Set.of("فلفل اسود", "كمون");

    private static final Candidate KOSHARI = new Candidate("koshari",
            List.of("مكرونة", "عدس", "رز", "طماطم", "بصل", "زيت", "ملح"),
            Set.of(Mood.FAMILY), Set.of(Meal.LUNCH), 60);

    private static final Candidate PASTA_SAUCE = new Candidate("pasta-sauce",
            List.of("مكرونة", "طماطم", "ثوم", "زيت", "ملح", "فلفل اسود"),
            Set.of(Mood.FAST), Set.of(Meal.LUNCH, Meal.DINNER), 25);

    private static final Candidate FRIES = new Candidate("fries",
            List.of("بطاطس", "زيت", "ملح"),
            Set.of(Mood.FAST), Set.of(Meal.LUNCH, Meal.DINNER), 20);

    private static final Candidate MASHED = new Candidate("mashed",
            List.of("بطاطس", "بصل", "زيت", "ملح", "فلفل اسود"),
            Set.of(Mood.LIGHT), Set.of(Meal.LUNCH, Meal.DINNER), 30);

    private static final Set<String> PASTA_LENTILS = Set.of("مكرونة", "عدس", "فلفل اسود", "طماطم");

    @Test
    void dishesThatIgnoreTheSelectionAreDropped() {
        List<Ranked> result = SuggestionRanker.rank(List.of(FRIES, MASHED, PASTA_SAUCE, KOSHARI),
                PASTA_LENTILS, STAPLES, SPICES, null, null, 2, 2);

        assertEquals(List.of("koshari", "pasta-sauce"), result.stream().map(Ranked::id).toList());
    }

    @Test
    void dishUsingMostOfTheSelectionComesFirst() {
        // Even with the catalog's looser rule (one main ingredient is enough).
        List<Ranked> result = SuggestionRanker.rank(List.of(FRIES, PASTA_SAUCE, KOSHARI),
                PASTA_LENTILS, STAPLES, SPICES, null, null, 2, 1);

        assertEquals("koshari", result.get(0).id());
        assertTrue(result.stream().noneMatch(r -> r.id().equals("fries")));
    }

    @Test
    void spiceAloneDoesNotMakeADishRelevant() {
        // mashed potatoes only share فلفل اسود with the selection
        List<Ranked> result = SuggestionRanker.rank(List.of(MASHED),
                PASTA_LENTILS, STAPLES, SPICES, null, null, 3, 1);
        assertTrue(result.isEmpty());
    }

    @Test
    void requiredMainIsCappedByWhatTheUserPicked() {
        assertEquals(1, SuggestionRanker.requiredMain(Set.of("بيض", "ملح"), STAPLES, SPICES, 2));
        assertEquals(0, SuggestionRanker.requiredMain(Set.of("كمون"), STAPLES, SPICES, 2));
        assertEquals(2, SuggestionRanker.requiredMain(PASTA_LENTILS, STAPLES, SPICES, 2));
    }
}
