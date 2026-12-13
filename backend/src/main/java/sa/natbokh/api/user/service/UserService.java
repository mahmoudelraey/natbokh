package sa.natbokh.api.user.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.CatalogService;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.common.exception.TooManyRequestsException;
import sa.natbokh.api.common.exception.UnauthorizedException;
import sa.natbokh.api.user.model.CookedEntry;
import sa.natbokh.api.user.model.TrendingDish;
import sa.natbokh.api.user.model.UserAccount;
import sa.natbokh.api.user.repository.UserRepository;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Base64;
import java.util.HexFormat;
import java.util.List;
import java.util.Objects;
import java.util.Optional;

/**
 * "Sign in with Google" and the user's cooked-dish history.
 * Accounts from the old mobile-number login keep working while their phone stays logged in,
 * and move to Google the first time that phone signs in with Google.
 */
@Service
public class UserService {

    /** Enough for "this week + last week" whatever day the week starts on. */
    public static final Duration HISTORY_WINDOW = Duration.ofDays(15);
    /** Finishing the same dish twice within this time counts once (double taps, retries). */
    static final Duration SAME_DISH_GAP = Duration.ofMinutes(30);
    static final int HISTORY_LIMIT = 300;
    static final int MAX_DISH_JSON = 30_000;
    /** "النهارده" starts at midnight Egypt time. */
    static final ZoneId DAY_ZONE = ZoneId.of("Africa/Cairo");
    /** Home shows the first few; "المزيد" opens the whole list. */
    static final int TRENDING_LIMIT = 30;
    /** The home screen asks on every open; the list only needs to be roughly fresh. */
    static final Duration TRENDING_CACHE = Duration.ofMinutes(2);

    /** Anonymous cooks counted per network per day (many phones share one mobile IP). */
    static final int ANONYMOUS_COOKS_PER_IP = 200;

    /** The app's anonymous install id (same rule as the AI quota). */
    private static final java.util.regex.Pattern DEVICE_ID = java.util.regex.Pattern.compile("[A-Za-z0-9_-]{8,64}");

    /** A dish on "الأكتر طبخاً النهارده". */
    public record Trending(DishDto dish, int cooks) {
    }

    private record TrendingCache(LocalDate day, Instant at, List<Trending> items) {
    }

    private volatile TrendingCache trendingCache;

    public record Session(String token, UserAccount user) {
    }

    private final UserRepository store;
    private final CatalogService catalog;
    private final AiDishRepository aiDishes;
    private final ObjectMapper json;
    private final Clock clock;
    private final LoginRateLimiter limiter;
    private final GoogleTokens google;
    private final SecureRandom random = new SecureRandom();

    @Autowired
    public UserService(UserRepository store, CatalogService catalog, AiDishRepository aiDishes, ObjectMapper json,
                       GoogleTokens google) {
        this(store, catalog, aiDishes, json, google, Clock.systemUTC(), new LoginRateLimiter(10, Clock.systemUTC()));
    }

    UserService(UserRepository store, CatalogService catalog, AiDishRepository aiDishes, ObjectMapper json,
                GoogleTokens google, Clock clock, LoginRateLimiter limiter) {
        this.google = google;
        this.store = store;
        this.catalog = catalog;
        this.aiDishes = aiDishes;
        this.json = json;
        this.clock = clock;
        this.limiter = limiter;
    }

    // ---- login ----

    /**
     * Logs in with the ID token from "Sign in with Google" (the first login creates the account).
     * {@code currentAuthorization}: the phone's current login, if any. An old phone account
     * gets Google added, or, when this Google account already exists, its history moves there.
     */
    public Session loginWithGoogle(String idToken, String currentAuthorization, String clientKey) {
        if (!limiter.tryAcquire(clientKey == null ? "?" : clientKey)) {
            throw new TooManyRequestsException("محاولات كتير، استنى دقيقة وجرّب تاني");
        }
        GoogleTokens.GoogleUser g = google.verify(idToken);
        Optional<UserAccount> current = token(currentAuthorization).flatMap(t -> store.userBySession(hash(t)));
        Optional<UserAccount> existing = store.userByGoogleSub(g.sub());

        UserAccount user;
        if (current.isPresent() && current.get().googleSub() == null) {
            UserAccount old = current.get();
            if (existing.isPresent()) {
                store.mergeInto(old.id(), existing.get().id());
                user = store.upsertGoogle(g);
            } else {
                user = store.linkGoogle(old.id(), g);
            }
            trendingCache = null;
        } else {
            user = store.upsertGoogle(g);
        }
        token(currentAuthorization).ifPresent(t -> store.deleteSession(hash(t))); // replaced by the new login
        return newSession(user);
    }

    /** The old mobile-number login: turned off (anyone could type someone else's number). */
    public Session phoneLoginRemoved() {
        throw new BadRequestException("الدخول برقم الموبايل اتقفل. حدّث التطبيق وادخل بحساب جوجل");
    }

    private Session newSession(UserAccount user) {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        store.saveSession(hash(token), user.id());
        return new Session(token, user);
    }

    /** The user for an "Authorization: Bearer …" header, or 401. */
    public UserAccount authenticate(String authorization) {
        return token(authorization)
                .flatMap(t -> store.userBySession(hash(t)))
                .orElseThrow(() -> new UnauthorizedException("سجّل دخولك الأول"));
    }

    public void logout(String authorization) {
        token(authorization).ifPresent(t -> store.deleteSession(hash(t)));
    }

    public void deleteAccount(UserAccount user) {
        store.deleteUser(user.id());
    }

    // ---- history ----

    /**
     * Saves a dish the user finished cooking. The recipe is looked up on the server
     * (catalog, or an AI dish that isn't rejected); {@code clientDish} is only used for
     * an AI dish the server never saved.
     */
    public CookedEntry recordCooked(UserAccount user, String dishId, DishDto clientDish) {
        DishDto dish = cookedDish(dishId, clientDish);

        Instant now = clock.instant();
        Optional<CookedEntry> recent = store.cookedSince(user.id(), now.minus(SAME_DISH_GAP), 20).stream()
                .filter(e -> e.dishId().equals(dishId))
                .findFirst();
        if (recent.isPresent()) {
            return recent.get();
        }
        String copy = toJson(dish);
        String name = dish.name() == null || dish.name().isBlank() ? "أكلة" : dish.name();
        if (name.length() > 120) {
            name = name.substring(0, 120);
        }
        long id = store.addCooked(user.id(), dishId, name, copy, now);
        trendingCache = null; // show the new cook on "الأكتر طبخاً النهارده" right away
        return new CookedEntry(id, dishId, name, copy, now);
    }

    /**
     * A cook by someone who isn't logged in: counts on "الأكتر طبخاً النهارده" only,
     * once per phone ({@code deviceId}, the app's anonymous id) per dish per day.
     * Each network gets {@link #ANONYMOUS_COOKS_PER_IP} a day, against scripted spam.
     */
    public void recordAnonymousCook(String deviceId, String ip, String dishId, DishDto clientDish) {
        if (deviceId == null || !DEVICE_ID.matcher(deviceId).matches()) {
            throw new BadRequestException("الجهاز مش معروف");
        }
        DishDto dish = cookedDish(dishId, clientDish);
        Instant now = clock.instant();
        LocalDate today = LocalDate.ofInstant(now, DAY_ZONE);
        String network = ip == null ? "" : ip.length() > 64 ? ip.substring(0, 64) : ip;
        if (store.anonymousCooksFrom(network, today) >= ANONYMOUS_COOKS_PER_IP) {
            return; // quietly not counted
        }
        if (store.addAnonymousCook(deviceId, dishId, today, nameOf(dish), toJson(dish), network, now)) {
            trendingCache = null;
        }
    }

    /** The recipe on the server (catalog, or an AI dish that isn't rejected), else the app's copy of an AI dish. */
    private DishDto cookedDish(String dishId, DishDto clientDish) {
        if (dishId == null || dishId.isBlank() || dishId.length() > 80) {
            throw new BadRequestException("الأكلة مش معروفة");
        }
        return findDish(dishId)
                .or(() -> Optional.ofNullable(clientDish)
                        .filter(d -> dishId.equals(d.id()) && dishId.startsWith("ai-")))
                .orElseThrow(() -> new NotFoundException("الأكلة مش موجودة"));
    }

    private static String nameOf(DishDto dish) {
        String name = dish.name() == null || dish.name().isBlank() ? "أكلة" : dish.name();
        return name.length() > 120 ? name.substring(0, 120) : name;
    }

    /** Dishes cooked in the last {@link #HISTORY_WINDOW}, newest first. */
    public List<CookedEntry> history(UserAccount user) {
        return store.cookedSince(user.id(), clock.instant().minus(HISTORY_WINDOW), HISTORY_LIMIT);
    }

    public void deleteCooked(UserAccount user, long entryId) {
        if (!store.deleteCooked(user.id(), entryId)) {
            throw new NotFoundException("مش لاقيين الأكلة دي في سجلك");
        }
        trendingCache = null;
    }

    /**
     * "الأكتر طبخاً النهارده": dishes cooked by the most people since midnight (Egypt time),
     * each person counted once per dish. Dishes that can't be opened any more
     * (rejected AI dishes, broken copies) are left out.
     */
    public List<Trending> trendingToday() {
        Instant now = clock.instant();
        LocalDate today = LocalDate.ofInstant(now, DAY_ZONE);
        TrendingCache cached = trendingCache;
        if (cached != null && cached.day().equals(today) && cached.at().plus(TRENDING_CACHE).isAfter(now)) {
            return cached.items();
        }
        Instant since = today.atStartOfDay(DAY_ZONE).toInstant();
        List<Trending> items = store.mostCookedSince(since, TRENDING_LIMIT * 2).stream()
                .map(t -> currentDish(t).map(d -> new Trending(d, t.cooks())).orElse(null))
                .filter(Objects::nonNull)
                .limit(TRENDING_LIMIT)
                .toList();
        trendingCache = new TrendingCache(today, now, items);
        return items;
    }

    /** The live recipe when there is one; the saved copy only for AI dishes the server never kept. */
    private Optional<DishDto> currentDish(TrendingDish t) {
        Optional<DishDto> live = findDish(t.dishId());
        if (live.isPresent()) {
            return live;
        }
        boolean rejectedOrRemoved = !t.dishId().startsWith("ai-") || aiDishes.find(t.dishId()).isPresent();
        if (rejectedOrRemoved) {
            return Optional.empty();
        }
        try {
            return Optional.ofNullable(json.readValue(t.dishJson(), DishDto.class));
        } catch (JsonProcessingException e) {
            return Optional.empty();
        }
    }

    public DishDto dishOf(CookedEntry entry) {
        try {
            return json.readValue(entry.dishJson(), DishDto.class);
        } catch (JsonProcessingException e) {
            return null;
        }
    }

    // ---- helpers ----

    private Optional<DishDto> findDish(String id) {
        try {
            return Optional.of(catalog.getDish(id));
        } catch (NotFoundException e) {
            return aiDishes.find(id)
                    .filter(d -> d.status() != AiDishStatus.REJECTED)
                    .map(AiDishRepository.StoredDish::dish);
        }
    }

    private String toJson(DishDto dish) {
        try {
            String s = json.writeValueAsString(dish);
            if (s.length() > MAX_DISH_JSON) {
                throw new BadRequestException("الوصفة كبيرة قوي");
            }
            return s;
        } catch (JsonProcessingException e) {
            throw new BadRequestException("الوصفة مش مفهومة");
        }
    }

    private static Optional<String> token(String authorization) {
        if (authorization == null || !authorization.regionMatches(true, 0, "Bearer ", 0, 7)) {
            return Optional.empty();
        }
        String t = authorization.substring(7).trim();
        return t.length() >= 20 && t.length() <= 100 ? Optional.of(t) : Optional.empty();
    }

    static String hash(String token) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
