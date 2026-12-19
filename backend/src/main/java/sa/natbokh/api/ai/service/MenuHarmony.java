package sa.natbokh.api.ai.service;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.regex.Pattern;

/**
 * Which dishes go together on one Egyptian table ("اقترح منيو كامل"). The AI is asked for
 * matching dishes, but small models still mix fish with ملوخية or give two rice dishes, so
 * every menu is checked here by the dish names.
 */
final class MenuHarmony {

    /** In the order they're shown in a menu. */
    enum Kind {
        SOUP, FISH, STEW, PROTEIN, LIVER, HEAVY, MAHSHI, FUL, FALAFEL, EGGS, CHEESE, FETEER,
        /** Not recognized: allowed with anything. */
        OTHER,
        RICE, SIDE, BREAD, SALAD,
        /** After the meal; only one in a menu. */
        SWEET
    }

    /** Never a menu on their own; the same one may come back in several menus. */
    private static final Set<Kind> SIDES = EnumSet.of(Kind.SOUP, Kind.RICE, Kind.SIDE, Kind.BREAD, Kind.SALAD,
            Kind.SWEET);

    /** Go with everything, fish too. */
    private static final Set<Kind> NEUTRAL = EnumSet.of(Kind.SIDE, Kind.BREAD, Kind.SALAD, Kind.OTHER,
            Kind.SWEET);

    /** Besides the neutral ones. Two dishes of the same kind never go together. */
    private static final Map<Kind, Set<Kind>> GOES_WITH = Map.ofEntries(
            Map.entry(Kind.SOUP, EnumSet.of(Kind.RICE, Kind.MAHSHI, Kind.STEW, Kind.PROTEIN, Kind.HEAVY, Kind.LIVER,
                    Kind.FUL, Kind.FALAFEL, Kind.CHEESE, Kind.FETEER, Kind.FISH)),
            Map.entry(Kind.RICE, EnumSet.of(Kind.SOUP, Kind.STEW, Kind.PROTEIN, Kind.LIVER, Kind.FISH)),
            Map.entry(Kind.MAHSHI, EnumSet.of(Kind.SOUP, Kind.STEW, Kind.PROTEIN)),
            Map.entry(Kind.HEAVY, EnumSet.of(Kind.SOUP, Kind.PROTEIN, Kind.LIVER, Kind.FISH)),
            Map.entry(Kind.STEW, EnumSet.of(Kind.SOUP, Kind.RICE, Kind.MAHSHI, Kind.PROTEIN)),
            Map.entry(Kind.PROTEIN, EnumSet.of(Kind.SOUP, Kind.RICE, Kind.MAHSHI, Kind.HEAVY, Kind.STEW)),
            Map.entry(Kind.FISH, EnumSet.of(Kind.SOUP, Kind.RICE, Kind.HEAVY)),
            Map.entry(Kind.LIVER, EnumSet.of(Kind.SOUP, Kind.RICE, Kind.HEAVY, Kind.FUL, Kind.FALAFEL, Kind.EGGS,
                    Kind.CHEESE)),
            Map.entry(Kind.FUL, EnumSet.of(Kind.SOUP, Kind.LIVER, Kind.FALAFEL, Kind.EGGS, Kind.CHEESE, Kind.FETEER)),
            Map.entry(Kind.FALAFEL, EnumSet.of(Kind.SOUP, Kind.LIVER, Kind.FUL, Kind.EGGS, Kind.CHEESE, Kind.FETEER)),
            Map.entry(Kind.EGGS, EnumSet.of(Kind.LIVER, Kind.FUL, Kind.FALAFEL, Kind.CHEESE, Kind.FETEER)),
            Map.entry(Kind.CHEESE, EnumSet.of(Kind.SOUP, Kind.LIVER, Kind.FUL, Kind.FALAFEL, Kind.EGGS, Kind.FETEER)),
            Map.entry(Kind.FETEER, EnumSet.of(Kind.SOUP, Kind.FUL, Kind.FALAFEL, Kind.EGGS, Kind.CHEESE)));

    private record Rule(Pattern name, Kind kind) {
    }

    private static Rule rule(String regex, Kind kind) {
        return new Rule(Pattern.compile(regex), kind);
    }

    /** First match wins. Names are normalized first (أ→ا, ة→ه). */
    private static final List<Rule> RULES = List.of(
            rule("^(ارز|رز) (ب|بال)لبن|^(ام علي|كنافه|بسبوسه|مهلبيه|قطايف|لقمه القاضي|زلابيه|بلح الشام|بقلاوه"
                    + "|كحك|غريبه|بسكوت|بيتي فور|كيك|كريم كراميل|صوابع زينب|عاشورا|سلطه (ال)?فواكه"
                    + "|كسكسي بالسكر|جلاش (حلو|بال(مكسرات|قشطه|مهلبيه|كريمه)))", Kind.SWEET),
            rule("^بليله", Kind.OTHER),
            rule("^(شوربه|عدس اصفر)", Kind.SOUP),
            rule("^(سلطه|طحينه|بابا غنوج|توميه|كول سلو|زبادي|مخلل|طرشي|تبوله|فتوش|لمون معصفر|ليمون معصفر|زيتون|حمص ب)|مخلل", Kind.SALAD),
            rule("بشاميل|^(مكرونه|نجرسكو|كشري|كبسه|مندي|فته|رقاق|حواوشي|شاورما|جلاش|ممبار|كبيبه|طاجن لسان|طاجن مكرونه)"
                    + "|^فطيره? ب?(ال)?لحمه", Kind.HEAVY),
            rule("^(ارز|رز|صياديه)", Kind.RICE),
            rule("^(سمك|صينيه سمك|طاجن (سمك|جمبري)|جمبري|سردين|رنجه|فسيخ|كابوريا|كاليماري|سبيط|تونه|بلطي|بوري)",
                    Kind.FISH),
            rule("^(حمام|فراخ|بط( |$)|ديك|ارانب|لحمه|كفته|كباب(?! حله)|ريش|موزه|روستو|بفتيك|بوفتيك|شيش|طرب|كوارع|استيك|وراك|صدور)",
                    Kind.PROTEIN),
            rule("^(كبده|سجق|مخ)", Kind.LIVER),
            rule("^محشي", Kind.MAHSHI),
            rule("^(ملوخيه|باميه|فاصوليا|بسله|لوبيا|خبيزه|قلقاس|سبانخ|تورلي|مسقعه|ويكا|كرشه|داود باشا|كباب حله"
                    + "|عدس|طاجن|كوسه|قرنبيط بالصلصه|صينيه)", Kind.STEW),
            rule("^(بيض|عجه|شكشوكه|اومليت|بطاطس بالبيض|طماطم بالبيض)", Kind.EGGS),
            rule("^(فول|بصاره)", Kind.FUL),
            rule("^(طعميه|فلافل)", Kind.FALAFEL),
            rule("^(جبنه|مش)( |$)|^عيش .*جبنه", Kind.CHEESE),
            rule("^(فطير|فطيره)", Kind.FETEER),
            // "بطاطس باللحمة" is a main dish, "بطاطس محمرة" a side.
            rule("^(بطاطس|باذنجان|قرنبيط) .*(لحمه|لحم|فراخ|كفته|مفروم)", Kind.STEW),
            rule("^(بطاطس|باذنجان|قرنبيط|سمبوسك)", Kind.SIDE),
            rule("^(عيش|خبز)", Kind.BREAD));

    private static final Pattern SEA = Pattern.compile(
            "سمك|جمبري|صياديه|سردين|رنجه|فسيخ|كابوريا|كاليماري|سبيط|سي فود|تونه|بلطي|بوري|فواكه البحر");

    private MenuHarmony() {
    }

    private static String normalize(String name) {
        return name == null ? "" : name.replace("ـ", "")
                .replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ة', 'ه').replace('ى', 'ي')
                .replaceAll("\\s+", " ").strip();
    }

    static Set<Kind> kinds(String name) {
        String n = normalize(name);
        Kind main = RULES.stream().filter(r -> r.name().matcher(n).find()).map(Rule::kind)
                .findFirst().orElse(Kind.OTHER);
        Set<Kind> out = EnumSet.of(main);
        // Two dishes in one name: "ملوخية بالفراخ ورز", "فول وطعمية", "فول بالبيض".
        if (n.matches(".* (و|مع |بال)(ال)?(ا?رز)( .*)?") && main != Kind.RICE) {
            out.add(Kind.RICE);
        }
        // Fish cooked in its rice (صيادية، رز بالجمبري) is a main dish.
        if (main == Kind.RICE && SEA.matcher(n).find()) {
            out.add(Kind.FISH);
        }
        if (main == Kind.FUL && n.contains("طعميه")) {
            out.add(Kind.FALAFEL);
        }
        if (main == Kind.FUL && n.contains("بيض")) {
            out.add(Kind.EGGS);
        }
        return out;
    }

    private static final Set<Kind> APPETIZERS = EnumSet.of(Kind.SOUP, Kind.SALAD, Kind.SIDE);

    /**
     * Soup, salad, pickles, fries… (مقبلات): served next to a main dish, never the غدا or عشا
     * on its own.
     */
    public static boolean isAppetizer(String name) {
        return APPETIZERS.containsAll(kinds(name));
    }

    /** Dishes eaten at عشا, not غدا, in Egyptian homes. */
    private static final Pattern DINNER_ONLY = Pattern.compile("^مسقعه");

    static boolean isDinnerOnly(String name) {
        return DINNER_ONLY.matcher(normalize(name)).find();
    }

    /** A sweet (حلو). */
    public static boolean isSweet(String name) {
        return kinds(name).equals(EnumSet.of(Kind.SWEET));
    }

    /**
     * Whether a dish with this name belongs in this meal: غدا and عشا are main dishes, so no
     * soups, salads or sweets on their own (they're under مقبلات and حلو).
     */
    public static boolean fitsMeal(String name, sa.natbokh.api.catalog.model.Meal meal) {
        if (meal == sa.natbokh.api.catalog.model.Meal.LUNCH && isDinnerOnly(name)) {
            return false;
        }
        if (meal != sa.natbokh.api.catalog.model.Meal.LUNCH && meal != sa.natbokh.api.catalog.model.Meal.DINNER) {
            return true;
        }
        return !isAppetizer(name) && !isSweet(name);
    }

    /**
     * The meals an AI dish is saved under: a side or a sweet goes under مقبلات or حلو whatever
     * meal it was suggested for (a menu's salad is not a lunch). Breakfast keeps its sides
     * (بطاطس محمرة، بابا غنوج are breakfast too).
     */
    public static Set<sa.natbokh.api.catalog.model.Meal> mealsFor(String name, sa.natbokh.api.catalog.model.Meal asked) {
        var appetizer = sa.natbokh.api.catalog.model.Meal.APPETIZER;
        if (isSweet(name)) {
            return Set.of(sa.natbokh.api.catalog.model.Meal.DESSERT);
        }
        if (isDinnerOnly(name)) {
            return Set.of(sa.natbokh.api.catalog.model.Meal.DINNER);
        }
        if (isAppetizer(name)) {
            return asked == sa.natbokh.api.catalog.model.Meal.BREAKFAST ? Set.of(asked, appetizer) : Set.of(appetizer);
        }
        return asked == null ? Set.of() : Set.of(asked);
    }

    /** Rice, salad, soup, bread…: fine to see again in another menu. */
    static boolean isSide(String name) {
        return SIDES.containsAll(kinds(name));
    }

    static boolean goTogether(String a, String b) {
        Set<Kind> ka = kinds(a);
        Set<Kind> kb = kinds(b);
        if (ka.contains(Kind.SWEET) && kb.contains(Kind.SWEET)) {
            return false;
        }
        boolean seaA = SEA.matcher(normalize(a)).find();
        boolean seaB = SEA.matcher(normalize(b)).find();
        if (seaA != seaB) {
            // Fish is eaten with rice, salad and bread, not with meat, stews or chicken soup.
            Set<Kind> other = seaA ? kb : ka;
            if (!other.stream().allMatch(k -> k == Kind.RICE || NEUTRAL.contains(k))) {
                return false;
            }
        }
        for (Kind x : ka) {
            for (Kind y : kb) {
                if (NEUTRAL.contains(x) || NEUTRAL.contains(y)) {
                    continue;
                }
                if (!GOES_WITH.get(x).contains(y)) {
                    return false;
                }
            }
        }
        return true;
    }

    /**
     * The biggest part of a suggested menu whose dishes all go together (the first one when equal),
     * in serving order: soup, main dish, rice, salad. Empty when fewer than two dishes are left,
     * or only side dishes.
     */
    static <T> List<T> pick(List<T> menu, Function<T, String> name) {
        List<T> dishes = menu.size() > 6 ? menu.subList(0, 6) : menu;
        List<T> best = List.of();
        for (int mask = (1 << dishes.size()) - 1; mask > 0; mask--) {
            List<T> part = new ArrayList<>();
            for (int i = 0; i < dishes.size(); i++) {
                // The first dish is the highest bit, so earlier dishes win when equal.
                if ((mask & (1 << (dishes.size() - 1 - i))) != 0) {
                    part.add(dishes.get(i));
                }
            }
            if (part.size() > best.size() && part.size() >= 2 && part.size() <= 4 && fits(part, name)) {
                best = part;
            }
        }
        return best.stream()
                .sorted(Comparator.comparing((T d) -> kinds(name.apply(d)).iterator().next()))
                .toList();
    }

    private static <T> boolean fits(List<T> part, Function<T, String> name) {
        if (part.stream().allMatch(d -> isSide(name.apply(d)))) {
            return false;
        }
        for (int i = 0; i < part.size(); i++) {
            for (int j = i + 1; j < part.size(); j++) {
                if (!goTogether(name.apply(part.get(i)), name.apply(part.get(j)))) {
                    return false;
                }
            }
        }
        return true;
    }
}
