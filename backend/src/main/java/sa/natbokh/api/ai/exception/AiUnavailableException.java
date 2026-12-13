package sa.natbokh.api.ai.exception;

/** 503: Ollama is not running, the model is missing, or it is busy. */
public class AiUnavailableException extends RuntimeException {

    private static final long serialVersionUID = 1L;

    public AiUnavailableException(String message) {
        super(message);
    }
}
