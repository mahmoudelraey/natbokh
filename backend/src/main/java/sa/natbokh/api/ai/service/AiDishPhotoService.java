package sa.natbokh.api.ai.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.ai.repository.AiDishRepository.PhotoTodo;
import sa.natbokh.api.catalog.dto.CatalogDtos.ImageCredit;
import sa.natbokh.api.images.service.ImageStorage;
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
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * Real photos for AI dishes: a saved dish with no picture is searched on Pexels by its English
 * name, and the first good photo is downloaded into the images folder (so the app never depends
 * on Pexels being up) with its photographer for the credit. Runs in the background, a few dishes
 * a minute, so Pexels' free limit (200 requests an hour) is never reached.
 * Needs the "photos.pexels-key" setting; without it nothing happens.
 */
@Service
public class AiDishPhotoService {

    private static final Logger log = LoggerFactory.getLogger(AiDishPhotoService.class);

    static final String SEARCH = "https://api.pexels.com/v1/search";
    /** Each dish costs one search request; the photo download isn't counted by Pexels. */
    static final int DISHES_PER_RUN = 3;
    /** Pexels' "large" size: 940 px wide, usually 100–250 KB. */
    static final String SIZE = "large";

    /** Old dishes without an English name: this many per AI request, at most every 10 minutes. */
    static final int NAMES_PER_REQUEST = 20;
    static final Duration NAMES_EVERY = Duration.ofMinutes(10);

    private final AiDishRepository dishes;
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

    /** After a refused key or the hourly limit, wait before asking again. */
    private volatile Instant pausedUntil = Instant.EPOCH;

    public AiDishPhotoService(AiDishRepository dishes, ImageStorage images, SettingsService settings,
                              AiSuggestionService ai, ObjectMapper json) {
        this.dishes = dishes;
        this.images = images;
        this.settings = settings;
        this.ai = ai;
        this.json = json;
    }

    @Scheduled(initialDelay = 30_000, fixedDelay = 60_000)
    public void findPhotos() {
        String key = settings.current().pexelsKey();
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
            } else {
                dishes.markNoPhoto(d.id());
            }
        }
    }

    /** False when Pexels can't be used right now (stop this run). */
    private boolean findPhoto(PhotoTodo todo, String key) {
        String query = todo.nameEn() + " food";
        HttpResponse<String> res;
        try {
            res = http.send(HttpRequest.newBuilder(URI.create(SEARCH + "?per_page=5&orientation=landscape&query="
                                    + URLEncoder.encode(query, StandardCharsets.UTF_8)))
                            .header("Authorization", key)
                            .timeout(Duration.ofSeconds(15))
                            .GET().build(),
                    HttpResponse.BodyHandlers.ofString());
        } catch (IOException e) {
            log.warn("Pexels unreachable: {}", e.toString());
            return false;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        }
        if (res.statusCode() == 401 || res.statusCode() == 403) {
            log.warn("Pexels refused the API key (HTTP {}); check \"مفتاح Pexels API\" in the admin", res.statusCode());
            pausedUntil = clock.instant().plus(Duration.ofHours(1));
            return false;
        }
        if (res.statusCode() == 429) {
            log.info("Pexels hourly limit reached; trying again later");
            pausedUntil = clock.instant().plus(Duration.ofMinutes(30));
            return false;
        }
        if (res.statusCode() != 200) {
            log.warn("Pexels search for \"{}\" answered HTTP {}", query, res.statusCode());
            return false;
        }

        Optional<JsonNode> photo = firstPhoto(res.body());
        if (photo.isEmpty()) {
            log.info("No Pexels photo for AI dish {} (\"{}\")", todo.id(), query);
            dishes.markNoPhoto(todo.id());
            return true;
        }
        JsonNode p = photo.get();
        String src = p.path("src").path(SIZE).asText("");
        byte[] bytes = download(src);
        if (bytes == null) {
            return true; // stays PENDING: tried again next minute
        }
        String address;
        try {
            address = images.save("dish", bytes);
        } catch (RuntimeException e) {
            log.warn("Pexels photo for AI dish {} not usable: {}", todo.id(), e.getMessage());
            dishes.markNoPhoto(todo.id());
            return true;
        }
        ImageCredit credit = new ImageCredit(
                p.path("photographer").asText("Pexels"),
                pexelsLink(p.path("url").asText("")),
                "Pexels");
        dishes.setPhoto(todo.id(), address, credit);
        log.info("Photo for AI dish {} (\"{}\"): {}", todo.id(), query, credit.url());
        return true;
    }

    private Optional<JsonNode> firstPhoto(String body) {
        try {
            for (JsonNode p : json.readTree(body).path("photos")) {
                if (isPexelsImage(p.path("src").path(SIZE).asText(""))) {
                    return Optional.of(p);
                }
            }
        } catch (IOException e) {
            log.warn("Unexpected Pexels answer: {}", e.toString());
        }
        return Optional.empty();
    }

    /** Only from Pexels' image server (the address comes from their answer, not from us). */
    static boolean isPexelsImage(String url) {
        try {
            URI u = URI.create(url);
            return "https".equals(u.getScheme()) && "images.pexels.com".equals(u.getHost());
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    /** The photo's page on Pexels (shown as the credit link); null when it isn't a Pexels page. */
    static String pexelsLink(String url) {
        try {
            URI u = URI.create(url);
            return "https".equals(u.getScheme()) && "www.pexels.com".equals(u.getHost()) ? url : null;
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private byte[] download(String url) {
        if (!isPexelsImage(url)) {
            return null;
        }
        try {
            HttpResponse<byte[]> res = http.send(HttpRequest.newBuilder(URI.create(url))
                            .timeout(Duration.ofSeconds(30)).GET().build(),
                    HttpResponse.BodyHandlers.ofByteArray());
            if (res.statusCode() != 200 || res.body().length == 0 || res.body().length > ImageStorage.MAX_BYTES) {
                log.warn("Pexels photo download {} answered HTTP {} ({} bytes)", url, res.statusCode(),
                        res.body().length);
                return null;
            }
            return res.body();
        } catch (IOException e) {
            log.warn("Pexels photo download failed: {}", e.toString());
            return null;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        }
    }
}
