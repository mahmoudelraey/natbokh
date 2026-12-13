package sa.natbokh.api.ai.service;

import sa.natbokh.api.ai.model.AiRecipe;
import sa.natbokh.api.catalog.dto.CatalogDtos.CookStepDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.IngredientDto;
import sa.natbokh.api.catalog.model.Dish;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Turns the model's raw recipes into the same {@link SuggestionDto} the app
 * already shows. Pure Java (no Spring) so it is easy to test.
 *
 * - Ingredient names are mapped to our catalog names (دجاج -> فراخ) so chips,
 *   emoji and "missing" all line up with the rest of the app.
 * - Numbers are clamped to sane ranges; empty or broken dishes are dropped.
 */
public final class AiDishMapper {

    static final int MAX_INGREDIENTS = 15;
    static final int MAX_STEPS = 12;

    private static final String[][] PALETTE = {
            {"#FF7A59", "#F4D9A6", "#B5652B"},
            {"#B9A6FF", "#F2C46D", "#9C5222"},
            {"#9FD9A8", "#E06A3B", "#7DB46C"},
            {"#FFC46B", "#8B5A2B", "#E8C07A"},
            {"#FFB4A2", "#F2C46D", "#D9442B"},
            {"#C8FF4D", "#E8553A", "#FFE08A"},
    };

    private final Map<String, String> canonicalByWord = new HashMap<>();
    private final Set<String> staples = new LinkedHashSet<>();
    private final Set<String> spices = new LinkedHashSet<>();

    public AiDishMapper(List<IngredientDto> catalogIngredients) {
        for (IngredientDto i : catalogIngredients) {
            canonicalByWord.put(normalize(i.name()), i.name());
            for (String alias : i.aliases()) {
                canonicalByWord.put(normalize(alias), i.name());
            }
            if (i.staple()) {
                staples.add(i.name());
            }
            if ("SPICES".equals(i.category())) {
                spices.add(i.name());
            }
        }
    }

    /** Spices: using them counts less when ranking dishes. */
    public Set<String> spices() {
        return spices;
    }

    public Set<String> staples() {
        return staples;
    }

    /** Catalog name for what the model wrote, or the cleaned-up original. */
    public String canonical(String raw) {
        String clean = raw == null ? "" : raw.trim();
        String hit = canonicalByWord.get(normalize(clean));
        if (hit != null) {
            return hit;
        }
        // "فراخ مقطعة" / "بصلة كبيرة" / "الأرز" -> try the words one by one
        for (String word : normalize(clean).split("\\s+")) {
            String byWord = matchWord(word);
            if (byWord != null) {
                return byWord;
            }
        }
        return clean;
    }

    private String matchWord(String word) {
        String w = word.startsWith("ال") && word.length() > 3 ? word.substring(2) : word;
        for (String candidate : List.of(w, stripEnding(w))) {
            String hit = canonicalByWord.get(candidate);
            if (hit != null) {
                return hit;
            }
        }
        // "بصلتين" / "طماطمايه": catalog word is a prefix (only for words of 3+ letters)
        for (Map.Entry<String, String> e : canonicalByWord.entrySet()) {
            String key = e.getKey();
            if (key.length() >= 3 && !key.contains(" ") && w.startsWith(key)) {
                return e.getValue();
            }
        }
        return null;
    }

    /** English letters, digits, spaces and - ' only (it becomes a photo search), at most 60. */
    static String englishName(String raw) {
        if (raw == null) {
            return null;
        }
        String s = raw.replaceAll("[^A-Za-z0-9 '\\-]", " ").replaceAll("\\s+", " ").strip();
        if (s.length() < 3 || !s.matches(".*[A-Za-z]{3}.*")) {
            return null;
        }
        return s.length() > 60 ? s.substring(0, 60).strip() : s;
    }

    private static String stripEnding(String w) {
        for (String end : List.of("ات", "ه", "ي")) {
            if (w.length() > end.length() + 2 && w.endsWith(end)) {
                return w.substring(0, w.length() - end.length());
            }
        }
        return w;
    }

    public List<SuggestionDto> toSuggestions(
            List<AiRecipe.Dish> raw, Set<String> have, Mood mood, Meal meal, String idSeed) {

        List<SuggestionDto> out = new ArrayList<>();
        Set<String> seenNames = new LinkedHashSet<>();
        int index = 0;

        for (AiRecipe.Dish d : raw == null ? List.<AiRecipe.Dish>of() : raw) {
            if (d == null || isBlank(d.name()) || d.ingredients() == null || d.steps() == null) {
                continue;
            }
            String name = d.name().trim();
            if (!seenNames.add(normalize(name))) {
                continue; // duplicate dish
            }

            // Ingredients: canonical names, no duplicates, sane quantities
            Map<String, DishIngredientDto> lines = new LinkedHashMap<>();
            for (AiRecipe.Ingredient i : d.ingredients()) {
                if (i == null || isBlank(i.name()) || lines.size() >= MAX_INGREDIENTS) {
                    continue;
                }
                String n = canonical(i.name());
                double qty = i.qty() == null || i.qty() <= 0 ? 1 : Math.min(i.qty(), 5000);
                String unit = isBlank(i.unit()) ? "حسب الرغبة" : i.unit().trim();
                lines.putIfAbsent(n, new DishIngredientDto(n, round(qty), unit));
            }
            if (lines.isEmpty()) {
                continue;
            }

            // Steps: text + timer + which of the dish's ingredients are mentioned
            List<CookStepDto> steps = new ArrayList<>();
            for (AiRecipe.Step s : d.steps()) {
                if (s == null || isBlank(s.text()) || steps.size() >= MAX_STEPS) {
                    continue;
                }
                int seconds = s.minutes() == null || s.minutes() < 0
                        ? 0
                        : (int) Math.min(Math.round(s.minutes() * 60), 6 * 3600);
                steps.add(new CookStepDto(s.text().trim(), seconds, mentioned(s.text(), lines.keySet())));
            }
            if (steps.isEmpty()) {
                continue;
            }

            List<String> missing = lines.keySet().stream()
                    .filter(n -> !have.contains(n) && !staples.contains(n))
                    .toList();
            int percent = Math.round((lines.size() - missing.size()) * 100f / lines.size());

            String[] colors = PALETTE[index % PALETTE.length];
            int minutes = clamp(d.minutes(), 5, 600, 30);
            DishDto dish = new DishDto(
                    "ai-" + idSeed + "-" + (index + 1),
                    name,
                    isBlank(d.subtitle()) ? "اقتراح المساعد الذكي" : d.subtitle().trim(),
                    minutes,
                    isBlank(d.level()) ? "سهلة" : d.level().trim(),
                    clamp(d.servings(), 1, 20, 4),
                    mood == null ? Set.of() : Set.of(mood),
                    meal == null ? Set.of() : Set.of(meal),
                    colors[0], colors[1], colors[2],
                    null, null,
                    List.copyOf(lines.values()),
                    steps,
                    true,
                    englishName(d.english()),
                    null);
            out.add(new SuggestionDto(dish, missing, percent));
            index++;
        }
        return out;
    }

    private List<String> mentioned(String text, Set<String> dishIngredients) {
        String t = normalize(text);
        List<String> uses = new ArrayList<>();
        for (String n : dishIngredients) {
            if (t.contains(normalize(n))) {
                uses.add(n);
                continue;
            }
            for (Map.Entry<String, String> e : canonicalByWord.entrySet()) {
                if (e.getValue().equals(n) && t.contains(e.getKey())) {
                    uses.add(n);
                    break;
                }
            }
        }
        return uses;
    }

    /** Same idea as the app: ignore alef/taa-marbuta spelling differences. */
    static String normalize(String s) {
        return s == null ? "" : s.trim().toLowerCase(Locale.ROOT)
                .replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')
                .replace('ة', 'ه').replace('ى', 'ي')
                .replaceAll("[\\u064B-\\u0652]", "")   // tashkeel
                .replaceAll("\\s+", " ");
    }

    private static int clamp(Integer v, int min, int max, int fallback) {
        if (v == null) {
            return fallback;
        }
        return Math.max(min, Math.min(max, v));
    }

    private static double round(double v) {
        return Math.round(v * 4) / 4.0; // quarters are enough for recipes
    }

    private static boolean isBlank(String s) {
        return s == null || s.isBlank();
    }
}
