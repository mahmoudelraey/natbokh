package sa.natbokh.api.photos.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * Our own photos of famous Egyptian dishes, shipped inside the backend
 * ({@code resources/dish-photos}: the photos plus {@code photos.json} with the names of each).
 * A dish with no photo of its own gets the library photo whose name matches its name, so the
 * app shows a real photo without any outside service.
 *
 * <p>To add a photo: put {@code slug.jpg} in that folder (about 1024 px wide) and a line in
 * {@code photos.json}. Replace a photo under the same name rather than deleting it: dishes
 * keep its address.
 */
@Service
public class DishPhotoLibrary {

    private static final Logger log = LoggerFactory.getLogger(DishPhotoLibrary.class);

    public static final String URL_PREFIX = "/api/v1/images/library/";
    static final String FOLDER = "dish-photos/";
    /** Ingredient photos: "ingredient-banana.jpg" is {@code ingredient-photos/banana.jpg}. */
    private static final String INGREDIENT_FOLDER = "ingredient-photos/";
    private static final String INGREDIENT_PREFIX = "ingredient-";
    private static final Pattern FILE = Pattern.compile("^[a-z0-9-]{1,60}\\.jpg$");

    /** One line of photos.json. {@code not}: words that mean a different dish ("كباب حلة"). */
    record Entry(String file, List<String> ar, List<String> en, List<String> not) {}

    /** One photo with its names, already split into comparable words. */
    record Photo(String file, List<List<String>> arNames, List<Set<String>> enNames, Set<String> not) {}

    private final List<Photo> photos;
    private final Set<String> files;

    public DishPhotoLibrary(ObjectMapper json) {
        List<Entry> entries = load(json);
        List<Photo> list = new ArrayList<>();
        Set<String> names = new HashSet<>();
        for (Entry e : entries) {
            if (e.file() == null || !FILE.matcher(e.file()).matches()
                    || !new ClassPathResource(FOLDER + e.file()).exists()) {
                log.warn("Dish photo library: skipping \"{}\" (bad name or file missing)", e.file());
                continue;
            }
            List<List<String>> ar = new ArrayList<>();
            for (String n : nullToEmpty(e.ar())) {
                List<String> w = arabicWords(n);
                if (!w.isEmpty()) {
                    ar.add(w);
                }
            }
            List<Set<String>> en = new ArrayList<>();
            for (String n : nullToEmpty(e.en())) {
                Set<String> w = englishWords(n);
                if (!w.isEmpty()) {
                    en.add(w);
                }
            }
            Set<String> not = new HashSet<>();
            for (String n : nullToEmpty(e.not())) {
                not.addAll(arabicWords(n));
            }
            list.add(new Photo(e.file(), ar, en, not));
            names.add(e.file());
        }
        this.photos = List.copyOf(list);
        this.files = Set.copyOf(names);
        log.info("Dish photo library: {} photos", photos.size());
    }

    private static List<Entry> load(ObjectMapper json) {
        ClassPathResource list = new ClassPathResource(FOLDER + "photos.json");
        if (!list.exists()) {
            return List.of();
        }
        try (InputStream in = list.getInputStream()) {
            return json.readValue(in, new TypeReference<List<Entry>>() {});
        } catch (IOException e) {
            throw new UncheckedIOException("Can't read " + FOLDER + "photos.json", e);
        }
    }

    public int size() {
        return photos.size();
    }

    /** The photo file behind an address name, e.g. "molokhia.jpg", if it is in the library. */
    public Optional<ClassPathResource> file(String name) {
        if (name.startsWith(INGREDIENT_PREFIX) && FILE.matcher(name).matches()) {
            ClassPathResource photo = new ClassPathResource(INGREDIENT_FOLDER + name.substring(INGREDIENT_PREFIX.length()));
            return photo.exists() ? Optional.of(photo) : Optional.empty();
        }
        return files.contains(name) ? Optional.of(new ClassPathResource(FOLDER + name)) : Optional.empty();
    }

    /** True for addresses that point into the library (never deleted as an "old upload"). */
    public static boolean isLibrary(String address) {
        return address != null && address.startsWith(URL_PREFIX);
    }

    /** The library photo for a dish with no photo of its own; the dish as it is otherwise. */
    public DishDto withPhoto(DishDto d) {
        if (d == null || d.cardImage() != null || d.heroImage() != null) {
            return d;
        }
        return find(d.name(), d.nameEn())
                .map(a -> new DishDto(d.id(), d.name(), d.subtitle(), d.minutes(), d.level(), d.baseServings(),
                        d.moods(), d.meals(), d.cardColor(), d.baseColor(), d.toppingColor(), a, a,
                        d.ingredients(), d.steps(), d.active(), d.nameEn(), null, d.aliases()))
                .orElse(d);
    }

    /**
     * The address of the photo whose name matches the dish, if any.
     * <ul>
     *   <li>Arabic (the AI's own name): every word of one of the photo's names is in the dish name,
     *       and the dish name starts with one of them (the dish's main word comes first:
     *       "ملوخية بالفراخ" is ملوخية, "سلطة عدس" is not عدس). The longest such name wins, so
     *       "محشي كرنب" beats plain "محشي".</li>
     *   <li>English, when the Arabic didn't match: the same words as one of the photo's English names.</li>
     * </ul>
     * A dish with one of the photo's "not" words never gets it ("كباب حلة" isn't grilled kebab).
     */
    public Optional<String> find(String name, String nameEn) {
        List<String> words = arabicWords(name);
        if (!words.isEmpty()) {
            Set<String> have = new HashSet<>(words);
            Photo best = null;
            int bestScore = 0;
            for (Photo p : photos) {
                if (p.not().stream().anyMatch(have::contains)) {
                    continue;
                }
                for (List<String> n : p.arNames()) {
                    if (n.size() > bestScore && n.contains(words.get(0)) && have.containsAll(n)) {
                        best = p;
                        bestScore = n.size();
                        if (n.size() == words.size()) {
                            return Optional.of(URL_PREFIX + p.file()); // same name
                        }
                    }
                }
            }
            if (best != null) {
                return Optional.of(URL_PREFIX + best.file());
            }
        }
        Set<String> en = englishWords(nameEn);
        if (!en.isEmpty()) {
            Set<String> have = new HashSet<>(words);
            for (Photo p : photos) {
                if (p.not().stream().noneMatch(have::contains) && p.enNames().contains(en)) {
                    return Optional.of(URL_PREFIX + p.file());
                }
            }
        }
        return Optional.empty();
    }

    // ------------------------------------------------------------ comparing names

    /** Words that only say how it's served ("طبق فول" is فول). */
    private static final Set<String> AR_SKIP = Set.of("طبق", "اكله", "وجبه", "مصري", "مصريه", "بيتي", "على", "علي",
            "في", "من", "مع", "طريقه", "عمل");

    /**
     * "الملوخيّة بالفراخ" -> [ملوخيه, فراخ]: no tashkeel, one form of each letter, and the
     * article (ال / بال / وال / لل) taken off.
     */
    static List<String> arabicWords(String s) {
        List<String> out = new ArrayList<>();
        if (s == null) {
            return out;
        }
        String n = s.replaceAll("[\\u064B-\\u065F\\u0670\\u0640]", "")
                .replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')
                .replace('ة', 'ه').replace('ى', 'ي');
        for (String w : n.split("[^\\u0621-\\u064A]+")) {
            for (String prefix : new String[] {"بال", "وال", "لل", "ال"}) {
                if (w.startsWith(prefix) && w.length() - prefix.length() >= 2) {
                    w = w.substring(prefix.length());
                    break;
                }
            }
            if (w.endsWith("اء") && w.length() > 3) {
                w = w.substring(0, w.length() - 1); // بيضاء = بيضا
            }
            if (w.length() >= 2 && !AR_SKIP.contains(w) && !out.contains(w)) {
                out.add(w);
            }
        }
        return out;
    }

    private static final Set<String> EN_SKIP = Set.of("with", "and", "the", "in", "of", "a", "style", "egyptian",
            "egypt", "homemade", "traditional", "dish", "recipe", "classic", "easy");

    static Set<String> englishWords(String s) {
        Set<String> out = new HashSet<>();
        if (s == null) {
            return out;
        }
        for (String w : s.toLowerCase(Locale.ROOT).split("[^a-z]+")) {
            if (!w.isEmpty() && !EN_SKIP.contains(w)) {
                out.add(stem(w));
            }
        }
        return out;
    }

    /** leaves -> leaf, tomatoes -> tomato, beans -> bean. */
    static String stem(String w) {
        if (w.endsWith("ves") && w.length() > 4) {
            return w.substring(0, w.length() - 3) + "f";
        }
        if (w.endsWith("oes") && w.length() > 4) {
            return w.substring(0, w.length() - 2);
        }
        if (w.endsWith("ies") && w.length() > 4) {
            return w.substring(0, w.length() - 3) + "y";
        }
        if (w.endsWith("s") && !w.endsWith("ss") && w.length() > 3) {
            return w.substring(0, w.length() - 1);
        }
        return w;
    }

    private static <T> List<T> nullToEmpty(List<T> l) {
        return l == null ? List.of() : l;
    }
}
