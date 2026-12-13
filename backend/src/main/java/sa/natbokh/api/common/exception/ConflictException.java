package sa.natbokh.api.common.exception;

/** 409: duplicate name/id, or deleting something that is still in use. */
public class ConflictException extends RuntimeException {

    private static final long serialVersionUID = 1L;

    public ConflictException(String message) {
        super(message);
    }
}
