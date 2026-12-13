package sa.natbokh.api.ai.exception;

import java.time.Duration;

/** The provider said "429 / quota used up". We skip it until {@link #retryAfter()} has passed. */
public class AiRateLimitedException extends AiUnavailableException {

    private static final long serialVersionUID = 1L;

    private final transient Duration retryAfter;

    public AiRateLimitedException(String message, Duration retryAfter) {
        super(message);
        this.retryAfter = retryAfter;
    }

    public Duration retryAfter() {
        return retryAfter;
    }
}
