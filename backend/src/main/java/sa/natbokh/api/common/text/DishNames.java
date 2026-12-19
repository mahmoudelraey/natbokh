package sa.natbokh.api.common.text;

import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Comparing Arabic dish names the way people (and the AI) write them.
 *
 * <ul>
 *   <li>{@link #key} forgives spelling: tashkeel and tatweel, أ/إ/آ/ا, ة/ه, ى/ي, ؤ/و, ئ/ي, and a
 *       leading "ال" on each word ("الكشرى" = "كشري").</li>
 *   <li>{@link #keys} also drops words that don't change the dish ("مصري", "بيتي", "على الطريقة
 *       المصرية") and treats words in brackets as another name: "طعمية (فلافل) مصري" is
 *       "طعمية" or "فلافل".</li>
 *   <li>{@link Index#find} finds our dish by its name or one of its other names, also inside a
 *       longer AI name that only adds what it's cooked with: "ملوخية بالفراخ" is our "ملوخية",
 *       but "كفتة داود باشا" is not our "كفتة".</li>
 * </ul>
 *
 * <p>Only for comparing: saved AI dishes keep their own key ({@code AiJob.normalize}).
 */
public final class DishNames {

    private static final Pattern MARKS = Pattern.compile("[\\u064B-\\u065F\\u0670\\u0640]");
    private static final Pattern NOT_LETTERS = Pattern.compile("[^\\p{L}\\p{N}]+");
    private static final Pattern BRACKETS = Pattern.compile("[(\\[{«](.*?)[)\\]}»]");
    /** "طعمية / فلافل", "طعمية أو فلافل": two names. */
    private static final Pattern OR = Pattern.compile("\\s*(?:/|،|,|\\s(?:او|أو)\\s)\\s*");

    /**
     * One-word names too common to stand for a dish on their own: "فول بالبيض" is not
     * plain فول, "رز بالشعرية" is not plain رز.
     */
    private static final Set<String> GENERIC = Set.of(
            "بيض", "رز", "صينيه", "شوربه", "سمك", "فراخ", "طاجن", "مكرونه", "بطاطس", "جبنه",
            "عيش", "سلطه", "فول", "ام", "كريم", "صوابع", "كسكسي", "فطير", "قرنبيط", "باذنجان",
            "لحمه", "كبده", "محشي", "عصير");

    /** Phrases that don't change the dish (in {@link #key} form). */
    private static final List<String> FILLER_PHRASES = List.of(
            "علي طريقه مصريه", "بطريقه مصريه", "علي طريقه بيتي", "زي مطاعم", "علي اصول",
            "بطريقه سهله", "بطريقه سريعه", "علي طريقتي");

    /** Single words that don't change the dish (in {@link #key} form). */
    private static final Set<String> FILLER_WORDS = Set.of(
            "مصري", "مصريه", "بيتي", "بيتيه", "اصلي", "اصليه", "سهل", "سهله", "سريع", "سريعه",
            "لذيذ", "لذيذه", "شهي", "شهيه", "تقليدي", "تقليديه");

    private DishNames() {
    }

    /** "الكُشرى  المصري" -> "كشري مصري". */
    public static String key(String name) {
        return String.join(" ", words(name));
    }

    /** The comparable words of a name, without "ال" at their start. */
    public static List<String> words(String name) {
        if (name == null) {
            return List.of();
        }
        String n = MARKS.matcher(name).replaceAll("")
                .replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ٱ', 'ا')
                .replace('ة', 'ه').replace('ى', 'ي').replace('ؤ', 'و').replace('ئ', 'ي')
                .toLowerCase();
        List<String> out = new ArrayList<>();
        for (String w : NOT_LETTERS.split(n)) {
            if (w.isEmpty()) {
                continue;
            }
            out.add(w.startsWith("ال") && w.length() > 3 ? w.substring(2) : w);
        }
        return out;
    }

    /**
     * Every way to read a name, most complete first: as written, without filler words, and
     * each part in brackets on its own. "طعمية (فلافل) مصري" -> [طعميه فلافل مصري, طعميه, فلافل].
     */
    public static List<String> keys(String name) {
        if (name == null || name.isBlank()) {
            return List.of();
        }
        Set<String> out = new LinkedHashSet<>();
        out.add(key(name));
        List<String> inBrackets = new ArrayList<>();
        Matcher m = BRACKETS.matcher(name);
        while (m.find()) {
            inBrackets.add(m.group(1));
        }
        String outside = BRACKETS.matcher(name).replaceAll(" ");
        out.add(withoutFiller(outside));
        for (String part : OR.split(outside)) {
            out.add(withoutFiller(part));
        }
        for (String part : inBrackets) {
            for (String p : OR.split(part)) {
                out.add(withoutFiller(p));
            }
        }
        out.remove("");
        return List.copyOf(out);
    }

    private static String withoutFiller(String name) {
        String k = " " + key(name) + " ";
        for (String phrase : FILLER_PHRASES) {
            k = k.replace(" " + phrase + " ", " ");
        }
        List<String> kept = new ArrayList<>();
        for (String w : k.strip().split(" ")) {
            if (!w.isEmpty() && !FILLER_WORDS.contains(w)) {
                kept.add(w);
            }
        }
        // A name that is only filler stays as it is.
        return kept.isEmpty() ? key(name) : String.join(" ", kept);
    }

    /** Same dish by name ([a] or [b] may be the longer AI name). */
    public static boolean same(String a, String b) {
        for (String ka : keys(a)) {
            List<String> wa = List.of(ka.split(" "));
            for (String kb : keys(b)) {
                List<String> wb = List.of(kb.split(" "));
                if (wa.equals(wb) || contains(wa, wb) || contains(wb, wa)) {
                    return true;
                }
            }
        }
        return false;
    }

    /**
     * Whether [longer] is [shorter] plus words that only say what it's cooked with
     * ("بالفراخ", "باللحمه", "وجبنه"), and [shorter] names a dish on its own.
     */
    static boolean contains(List<String> longer, List<String> shorter) {
        if (shorter.isEmpty() || longer.size() <= shorter.size()
                || !longer.subList(0, shorter.size()).equals(shorter)) {
            return false;
        }
        if (shorter.size() == 1 && GENERIC.contains(shorter.get(0))) {
            return false;
        }
        for (String extra : longer.subList(shorter.size(), longer.size())) {
            if (!(extra.startsWith("ب") || extra.startsWith("و")) || extra.length() < 3) {
                return false;
            }
        }
        return true;
    }

    public static Index<DishDto> index(Collection<DishDto> dishes) {
        return index(dishes, DishDto::name, DishDto::aliases);
    }

    public static <T> Index<T> index(Collection<T> items, Function<T, String> name) {
        return index(items, name, t -> List.of());
    }

    public static <T> Index<T> index(Collection<T> items, Function<T, String> name,
                                     Function<T, ? extends Collection<String>> aliases) {
        return new Index<>(items, name, aliases);
    }

    /** Our dishes by every name they have, to find the one an AI name (or a search) means. */
    public static final class Index<T> {
        private final Map<String, T> byKey = new HashMap<>();
        private final Map<T, List<List<String>>> names = new LinkedHashMap<>();

        private Index(Collection<T> items, Function<T, String> name,
                      Function<T, ? extends Collection<String>> aliases) {
            // Own names first, so a dish's own name wins over another dish's other name.
            for (T item : items) {
                add(item, name.apply(item));
            }
            for (T item : items) {
                Collection<String> other = aliases.apply(item);
                if (other != null) {
                    other.forEach(a -> add(item, a));
                }
            }
        }

        private void add(T item, String name) {
            for (String k : keys(name)) {
                byKey.putIfAbsent(k, item);
                names.computeIfAbsent(item, x -> new ArrayList<>()).add(List.of(k.split(" ")));
            }
        }

        public boolean isEmpty() {
            return byKey.isEmpty();
        }

        /** Our dish with this name (or another name of it), or the one it is "with something"; null if none. */
        public T find(String name) {
            List<String> all = keys(name);
            for (String k : all) {
                T exact = byKey.get(k);
                if (exact != null) {
                    return exact;
                }
            }
            for (String k : all) {
                List<String> w = List.of(k.split(" "));
                // Longest of our names first: "محشي كرنب" before a plain "محشي".
                for (int n = w.size() - 1; n >= 1; n--) {
                    List<String> head = w.subList(0, n);
                    T d = byKey.get(String.join(" ", head));
                    if (d != null && contains(w, head)) {
                        return d;
                    }
                }
            }
            return null;
        }

        public boolean has(String name) {
            return find(name) != null;
        }

        /**
         * Items whose names look most like [name], best first (for "دي نفس أكلة…"): the one
         * {@link #find} gives, then by shared words, allowing one wrong letter in a word.
         */
        public List<T> similar(String name, int limit) {
            List<List<String>> query = new ArrayList<>();
            for (String k : keys(name)) {
                query.add(List.of(k.split(" ")));
            }
            Map<T, Double> score = new HashMap<>();
            names.forEach((item, itemNames) -> {
                double best = 0;
                for (List<String> a : query) {
                    for (List<String> b : itemNames) {
                        best = Math.max(best, overlap(a, b));
                    }
                }
                if (best > 0) {
                    score.put(item, best);
                }
            });
            T found = find(name);
            if (found != null) {
                score.put(found, 10.0);
            }
            return score.entrySet().stream()
                    .sorted(Map.Entry.<T, Double>comparingByValue(Comparator.reverseOrder()))
                    .limit(Math.max(1, limit))
                    .map(Map.Entry::getKey)
                    .toList();
        }
    }

    /** Shared words over all words (0..1); first words that match count double. */
    private static double overlap(List<String> a, List<String> b) {
        double shared = 0;
        for (int i = 0; i < a.size(); i++) {
            for (int j = 0; j < b.size(); j++) {
                if (closeWords(a.get(i), b.get(j))) {
                    shared += i == 0 && j == 0 ? 2 : 1;
                    break;
                }
            }
        }
        return shared / (Math.max(a.size(), b.size()) + 1);
    }

    /** Same word, allowing one wrong letter from 4 letters on. */
    private static boolean closeWords(String a, String b) {
        if (a.equals(b)) {
            return true;
        }
        if (Math.min(a.length(), b.length()) < 4 || Math.abs(a.length() - b.length()) > 1) {
            return false;
        }
        int i = 0;
        int j = 0;
        int edits = 0;
        while (i < a.length() && j < b.length()) {
            if (a.charAt(i) == b.charAt(j)) {
                i++;
                j++;
                continue;
            }
            if (++edits > 1) {
                return false;
            }
            if (a.length() > b.length()) {
                i++;
            } else if (b.length() > a.length()) {
                j++;
            } else {
                i++;
                j++;
            }
        }
        return edits + (a.length() - i) + (b.length() - j) <= 1;
    }
}
