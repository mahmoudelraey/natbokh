package sa.natbokh.api.user.model;

/**
 * A logged-in user. New accounts come from Google ({@code googleSub}, {@code email});
 * {@code phone} is only set on accounts from the old mobile-number login.
 */
public record UserAccount(long id, String phone, String name, String email, String photoUrl, String googleSub) {
}
