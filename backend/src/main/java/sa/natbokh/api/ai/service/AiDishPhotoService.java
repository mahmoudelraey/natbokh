package sa.natbokh.api.ai.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.ai.repository.AiDishRepository.PhotoTodo;
import sa.natbokh.api.catalog.dto.CatalogDtos.ImageCredit;
import sa.natbokh.api.images.service.ImageStorage;
import sa.natbokh.api.photos.service.DishPhotoLibrary;
import sa.natbokh.api.settings.service.SettingsService;

import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/**
 * Real photos for AI dishes.
 * <ol>
 *   <li>Our own photo library first ({@link DishPhotoLibrary}): new dishes get it when they are
 *       saved, and at every start the dishes still without a photo are checked again (the
 *       library may have new photos).</li>
 *   <li>Then, only if the "photos.pixabay-key" setting is filled in, Pixabay (below).</li>
 * </ol>
 * Pixabay: a saved dish with no picture is searched on Pixabay (food photos)
 * by its English name, and the first good photo is downloaded into the images folder, as
 * Pixabay asks (no hotlinking; the app never depends on Pixabay being up), with its author for
 * the credit. Runs in the background, a few dishes a minute: far under Pixabay's free limit
 * (100 requests a minute), and each dish is searched only once.
 * Needs the "photos.pixabay-key" setting; without it only the library is used.
 */
@Service
public class AiDishPhotoService {

    private static final Logger log = LoggerFactory.getLogger(AiDishPhotoService.class);

    static final String SEARCH = "https://pixabay.com/api/";
    /** Each dish costs one search request; the photo download isn't counted. */
    static final int DISHES_PER_RUN = 3;
    /** Pixabay's "largeImageURL": at most 1280 px, usually 150–400 KB. */
    static final String SIZE = "largeImageURL";
    /** Results checked per search (one request either way): the first ones are often loose matches. */
    static final int CANDIDATES = 30;

    /** Old dishes without an English name: this many per AI request, at most every 10 minutes. */
    static final int NAMES_PER_REQUEST = 20;
    static final Duration NAMES_EVERY = Duration.ofMinutes(10);

    private final AiDishRepository dishes;
    private final DishPhotoLibrary library;
    private final ImageStorage images;
    private final SettingsService settings;
    private final AiSuggestionService ai;
    private final ObjectMapper json;
    private volatile Instant namesAskedAt = Instant.EPOCH;
    private final HttpClient http = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build();
    private final Clock clock = Clock.systemUTC();

    /** After a refused key or the rate limit, wait before asking again. */
    private volatile Instant pausedUntil = Instant.EPOCH;

    public AiDishPhotoService(AiDishRepository dishes, DishPhotoLibrary library, ImageStorage images,
                              SettingsService settings, AiSuggestionService ai, ObjectMapper json) {
        this.dishes = dishes;
        this.library = library;
        this.images = images;
        this.settings = settings;
        this.ai = ai;
        this.json = json;
    }

    /** Dishes saved before the library (or before its newest photos) get their photo now. */
    @EventListener(ApplicationReadyEvent.class)
    public void useLibrary() {
        if (library.size() == 0) {
            return;
        }
        try {
            int found = 0;
            List<AiDishRepository.LibraryTodo> todo = dishes.withoutPhoto();
            for (AiDishRepository.LibraryTodo d : todo) {
                Optional<String> photo = library.find(d.name(), d.nameEn());
                if (photo.isPresent()) {
                    dishes.setPhoto(d.id(), photo.get(), null);
                    found++;
                }
            }
            log.info("Photo library: {} of {} AI dishes without a photo got one", found, todo.size());
        } catch (RuntimeException e) {
            log.warn("Photo library check failed: {}", e.toString());
        }
    }

    @Scheduled(initialDelay = 30_000, fixedDelay = 60_000)
    public void findPhotos() {
        String key = settings.current().pixabayKey();
        if (key == null || clock.instant().isBefore(pausedUntil)) {
            return;
        }
        try {
            List<PhotoTodo> todo = dishes.needingPhoto(DISHES_PER_RUN);
            for (PhotoTodo t : todo) {
                if (!findPhoto(t, key)) {
                    return;
                }
            }
            if (todo.size() < DISHES_PER_RUN) {
                nameOldDishes();
            }
        } catch (RuntimeException e) {
            log.warn("Photo search failed: {}", e.toString());
        }
    }

    /**
     * Dishes saved before the AI gave English names: ask for them in one request. A dish the AI
     * couldn't name is left without a photo (the admin can still upload one).
     */
    private void nameOldDishes() {
        Instant now = clock.instant();
        if (now.isBefore(namesAskedAt.plus(NAMES_EVERY))) {
            return;
        }
        List<AiDishRepository.NameTodo> old = dishes.needingEnglishName(NAMES_PER_REQUEST);
        if (old.isEmpty()) {
            return;
        }
        namesAskedAt = now;
        Map<String, String> names = ai.englishNames(old.stream().map(AiDishRepository.NameTodo::name).toList());
        if (names.isEmpty()) {
            return; // no AI service answered: try again later
        }
        for (AiDishRepository.NameTodo d : old) {
            String en = names.get(d.name());
            if (en != null) {
                dishes.setEnglishName(d.id(), en);
                // The English name may match a library photo the Arabic name didn't.
                library.find(d.name(), en).ifPresent(photo -> dishes.setPhoto(d.id(), photo, null));
            } else {
                dishes.markNoPhoto(d.id());
            }
        }
    }

    /** False when Pixabay can't be used right now (stop this run). */
    private boolean findPhoto(PhotoTodo todo, String key) {
        String query = todo.nameEn();
        HttpResponse<String> res;
        try {
            // The key is part of the address: never log this URI.
            URI uri = URI.create(SEARCH + "?image_type=photo&category=food&orientation=horizontal"
                    + "&safesearch=true&per_page=" + CANDIDATES + "&key=" + URLEncoder.encode(key, StandardCharsets.UTF_8)
                    + "&q=" + URLEncoder.encode(query, StandardCharsets.UTF_8));
            res = http.send(HttpRequest.newBuilder(uri).timeout(Duration.ofSeconds(15)).GET().build(),
                    HttpResponse.BodyHandlers.ofString());
        } catch (IOException e) {
            log.warn("Pixabay unreachable: {}", e.getClass().getSimpleName());
            return false;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        }
        // Pixabay answers a wrong key with 400 "Invalid or missing API key".
        if (res.statusCode() == 401 || res.statusCode() == 403
                || (res.statusCode() == 400 && res.body().toLowerCase().contains("key"))) {
            log.warn("Pixabay refused the API key (HTTP {}); check \"مفتاح Pixabay API\" in the admin",
                    res.statusCode());
            pausedUntil = clock.instant().plus(Duration.ofHours(1));
            return false;
        }
        if (res.statusCode() == 429) {
            log.info("Pixabay rate limit reached; trying again later");
            pausedUntil = clock.instant().plus(Duration.ofMinutes(10));
            return false;
        }
        if (res.statusCode() != 200) {
            log.warn("Pixabay search for \"{}\" answered HTTP {}", query, res.statusCode());
            return false;
        }

        Optional<JsonNode> photo = firstPhoto(res.body(), query);
        if (photo.isEmpty()) {
            log.info("No Pixabay photo tagged \"{}\" for AI dish {}", query, todo.id());
            dishes.markNoPhoto(todo.id());
            return true;
        }
        JsonNode p = photo.get();
        byte[] bytes = download(p.path(SIZE).asText(""));
        if (bytes == null) {
            return true; // stays PENDING: tried again next minute
        }
        String address;
        try {
            address = images.save("dish", bytes);
        } catch (RuntimeException e) {
            log.warn("Pixabay photo for AI dish {} not usable: {}", todo.id(), e.getMessage());
            dishes.markNoPhoto(todo.id());
            return true;
        }
        ImageCredit credit = new ImageCredit(
                p.path("user").asText("Pixabay"),
                pixabayLink(p.path("pageURL").asText("")),
                "Pixabay");
        dishes.setPhoto(todo.id(), address, credit);
        log.info("Photo for AI dish {} (\"{}\"): {}", todo.id(), query, credit.url());
        return true;
    }

    /** The first result that is really this dish: its tags must name it (see {@link #tagsMatch}). */
    private Optional<JsonNode> firstPhoto(String body, String nameEn) {
        try {
            for (JsonNode p : json.readTree(body).path("hits")) {
                if (isPixabayImage(p.path(SIZE).asText("")) && tagsMatch(nameEn, p.path("tags").asText(""))) {
                    return Optional.of(p);
                }
            }
        } catch (IOException e) {
            log.warn("Unexpected Pixabay answer: {}", e.getClass().getSimpleName());
        }
        return Optional.empty();
    }

    /**
     * Pixabay matches single words loosely ("ful medames" finds the full moon, "stuffed grape
     * leaves" finds vineyards), so a photo is used only when its own tags name the dish:
     * every important word of the English name must be in the tags ("molokhia with chicken"
     * needs molokhia and chicken). Plurals count as the same word (leaf/leaves, bean/beans).
     * No match = no photo; the app keeps its drawn plate, which is better than a wrong photo.
     */
    static boolean tagsMatch(String nameEn, String tags) {
        Set<String> tagWords = new HashSet<>();
        for (String w : tags.toLowerCase(Locale.ROOT).split("[^a-z]+")) {
            if (!w.isEmpty()) {
                tagWords.add(stem(w));
            }
        }
        List<String> needed = new ArrayList<>();
        for (String w : nameEn.toLowerCase(Locale.ROOT).split("[^a-z]+")) {
            if (w.length() >= 3 && !NOT_IMPORTANT.contains(w)) {
                needed.add(stem(w));
            }
        }
        return !needed.isEmpty() && tagWords.containsAll(needed);
    }

    /** Words that don't say which dish it is. */
    static final Set<String> NOT_IMPORTANT = Set.of(
            "with", "and", "the", "for", "from", "style", "egyptian", "egypt", "arabic", "arab",
            "homemade", "traditional", "dish", "food", "recipe", "fresh", "easy", "classic");

    /** leaves -> leaf, tomatoes -> tomato, beans -> bean (good enough to compare words). */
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

    /** Only from Pixabay's image server (the address comes from their answer, not from us). */
    static boolean isPixabayImage(String url) {
        try {
            URI u = URI.create(url);
            return "https".equals(u.getScheme()) && "cdn.pixabay.com".equals(u.getHost());
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    /** The photo's page on Pixabay (shown as the credit link); null when it isn't a Pixabay page. */
    static String pixabayLink(String url) {
        try {
            URI u = URI.create(url);
            return "https".equals(u.getScheme()) && "pixabay.com".equals(u.getHost()) ? url : null;
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private byte[] download(String url) {
        if (!isPixabayImage(url)) {
            return null;
        }
        try {
            HttpResponse<byte[]> res = http.send(HttpRequest.newBuilder(URI.create(url))
                            .timeout(Duration.ofSeconds(30)).GET().build(),
                    HttpResponse.BodyHandlers.ofByteArray());
            if (res.statusCode() != 200 || res.body().length == 0 || res.body().length > ImageStorage.MAX_BYTES) {
                log.warn("Pixabay photo download {} answered HTTP {} ({} bytes)", url, res.statusCode(),
                        res.body().length);
                return null;
            }
            return res.body();
        } catch (IOException e) {
            log.warn("Pixabay photo download failed: {}", e.getClass().getSimpleName());
            return null;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        }
    }
}
