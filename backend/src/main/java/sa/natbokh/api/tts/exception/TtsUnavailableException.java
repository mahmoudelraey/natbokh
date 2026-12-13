package sa.natbokh.api.tts.exception;

/** No server voice right now (not configured, monthly budget used, or Azure failed). */
public class TtsUnavailableException extends RuntimeException {
    public TtsUnavailableException(String message) {
        super(message);
    }
}
