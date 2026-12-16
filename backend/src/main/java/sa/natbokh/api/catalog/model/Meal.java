package sa.natbokh.api.catalog.model;

public enum Meal {
    BREAKFAST,
    LUNCH,
    DINNER,
    /** Soups, salads, dips and pickles (مقبلات). */
    APPETIZER,
    /** Sweets (حلو). */
    DESSERT;

    /** Breakfast, lunch or dinner: a full menu can be suggested for it. */
    public boolean isMainMeal() {
        return this != APPETIZER && this != DESSERT;
    }
}
