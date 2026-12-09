package sa.natbokh.api.ai;

import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.web.dto.Dtos.DishDto;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

/** Where AI dishes and their feedback are kept (Postgres in the app, in-memory in tests). */
public interface AiDishStore {

    record StoredDish(String id, String provider, AiDishStatus status, DishDto dish) {
    }

    record Counts(AiDishStatus status, boolean adminLocked, int completions, int likes, int dislikes) {
    }

    record AdminRow(String id, String provider, AiDishStatus status, boolean adminLocked, int timesSuggested,
                    int completions, int likes, int dislikes, Instant createdAt, DishDto dish) {
    }

    /**
     * Saves a dish, or — when a dish with the same normalized name exists — counts one more
     * suggestion and returns the existing one (so every user gets the same id for it).
     */
    StoredDish save(String provider, String cuisine, DishDto dish);

    /** PENDING and TRUSTED dishes of a cuisine for the meal (any meal when null), most suggested first. */
    List<StoredDish> findReusable(Meal meal, String cuisine, int limit);

    /** TRUSTED dishes: shown in the normal catalog. */
    List<DishDto> findTrusted();

    Optional<StoredDish> find(String id);

    /** Upserts one device's feedback and recounts the dish's counters. */
    Counts recordFeedback(String dishId, String deviceId, boolean completed, int seconds, boolean valid,
                          Boolean liked);

    void setStatus(String id, AiDishStatus status, boolean adminLocked);

    List<AdminRow> listForAdmin(AiDishStatus status);

    boolean delete(String id);

    /** Sets the dish's photos inside its saved recipe (null = none). */
    void setImages(String id, String cardImage, String heroImage);
}
