package sa.natbokh.api.user;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.AiDishStatus;
import sa.natbokh.api.ai.AiDishStore;
import sa.natbokh.api.service.BadRequestException;
import sa.natbokh.api.service.CatalogService;
import sa.natbokh.api.service.NotFoundException;
import sa.natbokh.api.web.dto.Dtos.DishDto;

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
 * Login with a mobile number (no SMS check for now) and the user's cooked-dish history.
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

    /** A dish on "الأكتر طبخاً النهارده". */
    public record Trending(DishDto dish, int cooks) {
    }

    private record TrendingCache(LocalDate day, Instant at, List<Trending> items) {
    }

    private volatile TrendingCache trendingCache;

    public record Session(String token, UserAccount user) {
    }

    private final UserStore store;
    private final CatalogService catalog;
    private final AiDishStore aiDishes;
    private final ObjectMapper json;
    private final Clock clock;
    private final LoginRateLimiter limiter;
    private final SecureRandom random = new SecureRandom();

    @Autowired
    public UserService(UserStore store, CatalogService catalog, AiDishStore aiDishes, ObjectMapper json) {
        this(store, catalog, aiDishes, json, Clock.systemUTC(), new LoginRateLimiter(10, Clock.systemUTC()));
    }

    UserService(UserStore store, CatalogService catalog, AiDishStore aiDishes, ObjectMapper json,
                Clock clock, LoginRateLimiter limiter) {
        this.store = store;
        this.catalog = catalog;
        this.aiDishes = aiDishes;
        this.json = json;
        this.clock = clock;
        this.limiter = limiter;
    }

    // ---- login ----

    public Session login(String rawPhone, String rawName, String clientKey) {
        if (!limiter.tryAcquire(clientKey == null ? "?" : clientKey)) {
            throw new TooManyRequestsException("محاولات كتير، استنى دقيقة وجرّب تاني");
        }
        String phone = PhoneNumbers.normalize(rawPhone)
                .orElseThrow(() -> new BadRequestException("رقم الموبايل مش صحيح"));
        String name = rawName == null || rawName.isBlank() ? null : rawName.trim();
        if (name != null && name.length() > 60) {
            name = name.substring(0, 60);
        }
        UserAccount user = store.upsert(phone, name);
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
        if (dishId == null || dishId.isBlank() || dishId.length() > 80) {
            throw new BadRequestException("الأكلة مش معروفة");
        }
        DishDto dish = findDish(dishId)
                .or(() -> Optional.ofNullable(clientDish).filter(d -> dishId.equals(d.id())))
                .orElseThrow(() -> new NotFoundException("الأكلة مش موجودة"));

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
        return new CookedEntry(id, dishId, name, copy, now);
    }

    /** Dishes cooked in the last {@link #HISTORY_WINDOW}, newest first. */
    public List<CookedEntry> history(UserAccount user) {
        return store.cookedSince(user.id(), clock.instant().minus(HISTORY_WINDOW), HISTORY_LIMIT);
    }

    public void deleteCooked(UserAccount user, long entryId) {
        if (!store.deleteCooked(user.id(), entryId)) {
            throw new NotFoundException("مش لاقيين الأكلة دي في سجلك");
        }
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
                    .map(AiDishStore.StoredDish::dish);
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
