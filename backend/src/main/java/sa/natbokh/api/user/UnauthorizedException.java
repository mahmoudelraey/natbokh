package sa.natbokh.api.user;

/** Missing or expired login: the app shows the login screen. */
public class UnauthorizedException extends RuntimeException {
    public UnauthorizedException(String message) {
        super(message);
    }
}
