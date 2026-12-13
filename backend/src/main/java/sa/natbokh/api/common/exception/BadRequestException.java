package sa.natbokh.api.common.exception;

/** 400: the request is well-formed but doesn't make sense (e.g. unknown ingredient). */
public class BadRequestException extends RuntimeException {

    private static final long serialVersionUID = 1L;

    public BadRequestException(String message) {
        super(message);
    }
}
