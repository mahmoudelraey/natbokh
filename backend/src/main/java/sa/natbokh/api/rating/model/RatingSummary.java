package sa.natbokh.api.rating.model;

/** Average stars and how many ratings a dish has. */
public record RatingSummary(double average, int count) {
}
