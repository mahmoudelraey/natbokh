package sa.natbokh.api.rating.service;

import org.springframework.stereotype.Service;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.DishLookup;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.rating.dto.RatingDtos.Ratings;
import sa.natbokh.api.rating.dto.RatingDtos.Review;
import sa.natbokh.api.rating.model.Rating;
import sa.natbokh.api.rating.model.RatingSummary;
import sa.natbokh.api.rating.repository.RatingRepository;
import sa.natbokh.api.user.model.UserAccount;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.regex.Pattern;

/** "قيّم الأكلة" (stars + an optional comment) after cooking. */
@Service
public class RatingService {

    static final int MAX_COMMENT = 300;
    /** Ratings per network per day (many phones share one mobile IP). */
    static final int RATINGS_PER_IP_PER_DAY = 200;
    static final int COMMENTS_SHOWN = 20;
    private static final Pattern DEVICE_ID = Pattern.compile("[A-Za-z0-9_-]{8,64}");
    /** Control characters and invisible direction marks that could break the page. */
    private static final Pattern UNSAFE = Pattern.compile("[\\p{Cntrl}&&[^\\n]]|[\\u200B-\\u200F\\u202A-\\u202E\\u2066-\\u2069]");

    private final RatingRepository ratings;
    private final DishLookup dishes;
    private final Clock clock = Clock.systemUTC();

    public RatingService(RatingRepository ratings, DishLookup dishes) {
        this.ratings = ratings;
        this.dishes = dishes;
    }

    /** Saves the phone's rating of a dish it cooked (again = replaces it), then the new totals. */
    public Ratings rate(String dishId, String deviceId, UserAccount user, String ip, int stars, String rawComment,
                        DishDto clientDish) {
        if (deviceId == null || !DEVICE_ID.matcher(deviceId).matches()) {
            throw new BadRequestException("الجهاز مش معروف");
        }
        if (stars < 1 || stars > 5) {
            throw new BadRequestException("التقييم من ١ لـ ٥ نجوم");
        }
        DishDto dish = dishes.resolve(dishId, clientDish);
        String network = ip == null ? "" : ip.length() > 64 ? ip.substring(0, 64) : ip;
        Instant now = clock.instant();
        if (ratings.countFrom(network, now.minus(Duration.ofDays(1))) >= RATINGS_PER_IP_PER_DAY) {
            throw new BadRequestException("تقييمات كتير النهارده، جرّب بكرة");
        }
        ratings.rate(dishId, DishLookup.nameOf(dish), deviceId, user == null ? null : user.id(), stars,
                cleanComment(rawComment), network, now);
        return ratings(dishId);
    }

    public Ratings ratings(String dishId) {
        if (dishId == null || dishId.isBlank() || dishId.length() > 80) {
            throw new NotFoundException("الأكلة مش موجودة");
        }
        RatingSummary s = ratings.summary(dishId);
        List<Review> reviews = ratings.comments(dishId, COMMENTS_SHOWN).stream()
                .map(r -> new Review(firstName(r.name()), r.stars(), r.comment(), r.createdAt()))
                .toList();
        return new Ratings(Math.round(s.average() * 10) / 10.0, s.count(), reviews);
    }

    public List<Rating> recentForAdmin(boolean commentsOnly) {
        return ratings.recent(commentsOnly, 300);
    }

    public void delete(long id) {
        if (!ratings.delete(id)) {
            throw new NotFoundException("التقييم مش موجود");
        }
    }

    static String cleanComment(String raw) {
        if (raw == null) {
            return null;
        }
        String s = UNSAFE.matcher(raw).replaceAll("").replaceAll("\\n{3,}", "\n\n").strip();
        if (s.isEmpty()) {
            return null;
        }
        return s.length() > MAX_COMMENT ? s.substring(0, MAX_COMMENT) : s;
    }

    /** Only the first name is shown next to a comment. */
    static String firstName(String name) {
        if (name == null || name.isBlank()) {
            return null;
        }
        String first = name.strip().split("\\s+")[0];
        return first.length() > 30 ? first.substring(0, 30) : first;
    }
}
