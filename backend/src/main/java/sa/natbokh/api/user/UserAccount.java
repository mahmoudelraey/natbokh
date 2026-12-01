package sa.natbokh.api.user;

/** A logged-in user. */
public record UserAccount(long id, String phone, String name) {
}
