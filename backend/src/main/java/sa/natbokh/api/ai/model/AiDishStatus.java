package sa.natbokh.api.ai.model;

/** Lifecycle of a saved AI dish. See V3__ai_dishes.sql. */
public enum AiDishStatus {
    PENDING,
    TRUSTED,
    REJECTED,
    HIDDEN;

    /** Can it be shown to users again? */
    public boolean reusable() {
        return this == PENDING || this == TRUSTED;
    }
}
