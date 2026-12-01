package sa.natbokh.api.ai;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Daily AI limits ({@code app.ai.quota}). Saved and cached answers don't count.
 *
 * @param deviceDailyLimit AI requests per phone per day (AI_DEVICE_DAILY_LIMIT)
 * @param ipDailyLimit     AI requests per network address per day, a backstop for apps
 *                         that reset their device id (AI_IP_DAILY_LIMIT)
 * @param zone             when the day starts over (midnight in this time zone)
 */
@ConfigurationProperties("app.ai.quota")
public record AiQuotaProperties(
        @DefaultValue("10") int deviceDailyLimit,
        @DefaultValue("40") int ipDailyLimit,
        @DefaultValue("Africa/Cairo") String zone) {
}
