package sa.natbokh.api.ai.config;

/**
 * Daily AI limits (stored in the database, edited in the admin). Saved and cached answers don't count.
 *
 * @param deviceDailyLimit AI requests per phone per day
 * @param ipDailyLimit     AI requests per network address per day, a backstop for apps
 *                         that reset their device id
 * @param zone             when the day starts over (midnight in this time zone)
 */
public record AiQuotaProperties(int deviceDailyLimit, int ipDailyLimit, String zone) {
}
