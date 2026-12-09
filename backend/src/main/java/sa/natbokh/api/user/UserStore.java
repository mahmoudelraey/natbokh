package sa.natbokh.api.user;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

/** Users, their sessions and the dishes they cooked. */
public interface UserStore {

    /** Creates the user on first login; updates the name when one is given. */
    UserAccount upsert(String phone, String name);

    void saveSession(String tokenHash, long userId);

    /** The session's user (and marks the session as used). */
    Optional<UserAccount> userBySession(String tokenHash);

    void deleteSession(String tokenHash);

    /** Deletes the user, their sessions and history. */
    void deleteUser(long userId);

    long addCooked(long userId, String dishId, String dishName, String dishJson, Instant cookedAt);

    /** Newest first. */
    List<CookedEntry> cookedSince(long userId, Instant since, int limit);

    boolean deleteCooked(long userId, long entryId);

    /** Dishes cooked by the most different users since {@code since}, most first. */
    /** Counts logged-in users and anonymous phones (each once per dish). */
    List<TrendingDish> mostCookedSince(Instant since, int limit);

    /** A cook by someone not logged in. False when this phone already counted this dish that day. */
    boolean addAnonymousCook(String deviceId, String dishId, java.time.LocalDate day, String dishName,
                             String dishJson, String ip, Instant cookedAt);

    /** Anonymous cooks from one network on one day (spam cap). */
    int anonymousCooksFrom(String ip, java.time.LocalDate day);
}
