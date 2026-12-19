package sa.natbokh.api.ai.repository;

import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.ImageCredit;
import sa.natbokh.api.catalog.model.Meal;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.Set;

/** Where AI dishes and their feedback are kept (Postgres in the app, in-memory in tests). */
public interface AiDishRepository {

    record StoredDish(String id, String provider, AiDishStatus status, DishDto dish) {
    }

    /** A dish still waiting for a photo search, by its English name. */
    record PhotoTodo(String id, String nameEn) {
    }

    record Counts(AiDishStatus status, boolean adminLocked, int completions, int likes, int dislikes) {
    }

    record AdminRow(String id, String provider, AiDishStatus status, boolean adminLocked, int timesSuggested,
                    int completions, int likes, int dislikes, Instant createdAt, DishDto dish,
                    boolean notEgyptian) {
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

    /** The saved dish with this normalized name ({@code AiJob.normalize}), any status. */
    Optional<StoredDish> findByNameKey(String nameKey);

    /** Which of these normalized names are already saved (any status). */
    Set<String> savedNameKeys(Collection<String> nameKeys);

    /**
     * The automatic check found it isn't an Egyptian home dish: REJECTED, so it isn't shown,
     * unless the admin chose its status.
     */
    void markNotEgyptian(String id);

    /** Upserts one device's feedback and recounts the dish's counters. */
    Counts recordFeedback(String dishId, String deviceId, boolean completed, int seconds, boolean valid,
                          Boolean liked);

    void setStatus(String id, AiDishStatus status, boolean adminLocked);

    List<AdminRow> listForAdmin(AiDishStatus status);

    /** Shown dishes (PENDING/TRUSTED) with an English name and no photo yet, oldest first. */
    List<PhotoTodo> needingPhoto(int limit);

    /** A photo found for the dish: used as its card and recipe picture, with the photographer. */
    void setPhoto(String id, String image, ImageCredit credit);

    /** Searched, nothing suitable: don't search again. */
    void markNoPhoto(String id);

    /** A dish with no photo yet (searched or not), to check against our photo library. */
    record LibraryTodo(String id, String name, String nameEn) {}

    /** Every kept dish with no photo, searched or not (a few thousand rows at most). */
    List<LibraryTodo> withoutPhoto();

    /** A dish saved before English names were asked for (id and Arabic name). */
    record NameTodo(String id, String name) {
    }

    /** Shown dishes waiting for a photo that still have no English name, oldest first. */
    List<NameTodo> needingEnglishName(int limit);

    void setEnglishName(String id, String nameEn);

    boolean delete(String id);

    /** Sets the dish's photos inside its saved recipe (null = none). */
    void setImages(String id, String cardImage, String heroImage);
}
