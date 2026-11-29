package sa.natbokh.api.service;

import org.junit.jupiter.api.Test;
import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.domain.Mood;
import sa.natbokh.api.service.SuggestionRanker.Candidate;
import sa.natbokh.api.service.SuggestionRanker.Ranked;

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
}
