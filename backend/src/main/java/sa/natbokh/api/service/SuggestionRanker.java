package sa.natbokh.api.service;

import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.domain.Mood;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Set;

/**
 * Pure ranking logic (no Spring, no database) so it is easy to test.
 *
 * <ol>
 *   <li>Keep dishes for the requested meal (if any).</li>
 *   <li>Missing = recipe ingredients the user doesn't have, ignoring staples.</li>
 *   <li>Keep dishes missing at most {@code maxMissing} ingredients.</li>
 *   <li>Dishes matching the mood first, then fewest missing, then fastest.</li>
 * </ol>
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

    private SuggestionRanker() {
    }

    public static List<Ranked> rank(
            List<Candidate> candidates,
            Set<String> have,
            Set<String> staples,
            Mood mood,
            Meal meal,
            int maxMissing) {

        record Scored(Candidate c, List<String> missing, boolean moodMatch) {
        }

        List<Scored> scored = new ArrayList<>();
        for (Candidate c : candidates) {
            if (meal != null && !c.meals().contains(meal)) {
                continue;
            }
            List<String> missing = c.ingredients().stream()
                    .filter(i -> !have.contains(i) && !staples.contains(i))
                    .toList();
            if (missing.size() <= maxMissing) {
                scored.add(new Scored(c, missing, mood != null && c.moods().contains(mood)));
            }
        }

        scored.sort(Comparator
                .comparing((Scored s) -> !s.moodMatch())       // mood matches first
                .thenComparingInt(s -> s.missing().size())     // then fewest missing
                .thenComparingInt(s -> s.c().minutes()));      // then fastest

        return scored.stream()
                .map(s -> new Ranked(s.c().id(), s.missing(), percent(s.c(), s.missing())))
                .toList();
    }

    private static int percent(Candidate c, List<String> missing) {
        int total = c.ingredients().size();
        if (total == 0) {
            return 100;
        }
        return Math.round((total - missing.size()) * 100f / total);
    }
}
