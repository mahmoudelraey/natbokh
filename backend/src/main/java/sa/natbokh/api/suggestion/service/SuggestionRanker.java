package sa.natbokh.api.suggestion.service;

import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * Pure ranking logic (no Spring, no database) so it is easy to test.
 *
 * <ol>
 *   <li>Keep dishes for the requested meal (if any).</li>
 *   <li>Missing = recipe ingredients the user doesn't have, ignoring staples.</li>
 *   <li>Keep dishes missing at most {@code maxMissing} ingredients.</li>
 *   <li>Keep only dishes that actually <b>use</b> the user's ingredients: at least
 *       {@code minMain} of the selected main ingredients (spices count less).</li>
 *   <li>Mood matches first, then the dish that uses most of what the user picked,
 *       then fewest missing, then fastest.</li>
 * </ol>
 *
 * Example: مكرونة + عدس + طماطم + فلفل أسود → كشري (uses 3) comes before
 * مكرونة بالصلصة (uses 2), and بطاطس محمرة (uses none) is dropped.
 */
public final class SuggestionRanker {

    public record Candidate(
            String id,
            List<String> ingredients,
            Set<Mood> moods,
            Set<Meal> meals,
            int minutes) {
    }

    public record Ranked(String id, List<String> missing, int percent) {
    }

    /** How well a dish uses what the user picked. */
    public record Coverage(int main, int minor) {
        /** Main ingredients count double, spices once. */
        public int score() {
            return main * 2 + minor;
        }
    }

    private SuggestionRanker() {
    }

    /** Old signature: no spices known, a dish must use at least one selected ingredient. */
    public static List<Ranked> rank(
            List<Candidate> candidates,
            Set<String> have,
            Set<String> staples,
            Mood mood,
            Meal meal,
            int maxMissing) {
        return rank(candidates, have, staples, Set.of(), mood, meal, maxMissing, 1);
    }

    /**
     * @param minor   ingredients that only flavour a dish (spices); using them counts less
     * @param minMain how many selected main ingredients a dish must use (capped at how many
     *                the user selected)
     */
    public static List<Ranked> rank(
            List<Candidate> candidates,
            Set<String> have,
            Set<String> staples,
            Set<String> minor,
            Mood mood,
            Meal meal,
            int maxMissing,
            int minMain) {

        record Scored(Candidate c, List<String> missing, Coverage cov, boolean moodMatch) {
        }

        int required = requiredMain(have, staples, minor, minMain);
        List<Scored> scored = new ArrayList<>();
        for (Candidate c : candidates) {
            if (meal != null && !c.meals().contains(meal)) {
                continue;
            }
            List<String> missing = c.ingredients().stream()
                    .filter(i -> !have.contains(i) && !staples.contains(i))
                    .distinct()
                    .toList();
            Coverage cov = coverage(c.ingredients(), have, staples, minor);
            if (missing.size() <= maxMissing && isRelevant(cov, required)) {
                scored.add(new Scored(c, missing, cov, mood != null && c.moods().contains(mood)));
            }
        }

        scored.sort(Comparator
                .comparing((Scored s) -> !s.moodMatch())                       // mood matches first
                .thenComparing(s -> s.cov().score(), Comparator.reverseOrder()) // uses most of what I have
                .thenComparingInt(s -> s.missing().size())                     // then fewest missing
                .thenComparingInt(s -> s.c().minutes()));                      // then fastest

        return scored.stream()
                .map(s -> new Ranked(s.c().id(), s.missing(), percent(s.c(), s.missing())))
                .toList();
    }

    /** Which of the user's (non-staple) ingredients the dish uses. */
    public static Coverage coverage(Collection<String> dishIngredients, Set<String> have,
                                    Set<String> staples, Set<String> minor) {
        int main = 0;
        int minorUsed = 0;
        for (String i : new LinkedHashSet<>(dishIngredients)) {
            if (!have.contains(i) || staples.contains(i)) {
                continue;
            }
            if (minor.contains(i)) {
                minorUsed++;
            } else {
                main++;
            }
        }
        return new Coverage(main, minorUsed);
    }

    /**
     * Main ingredients a dish must use: {@code minMain}, but never more than the user picked.
     * When the user picked only spices, a dish must use one of them.
     */
    public static int requiredMain(Set<String> have, Set<String> staples, Set<String> minor, int minMain) {
        long picked = have.stream().filter(i -> !staples.contains(i) && !minor.contains(i)).count();
        return (int) Math.min(Math.max(0, minMain), picked);
    }

    public static boolean isRelevant(Coverage cov, int requiredMain) {
        return cov.score() > 0 && cov.main() >= requiredMain;
    }

    private static int percent(Candidate c, List<String> missing) {
        int total = c.ingredients().size();
        if (total == 0) {
            return 100;
        }
        return Math.round((total - missing.size()) * 100f / total);
    }
}
