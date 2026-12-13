package sa.natbokh.api.ai.exception;

/** The phone used all of today's AI requests. */
public class AiQuotaExceededException extends RuntimeException {
    public AiQuotaExceededException(String message) {
        super(message);
    }
}
