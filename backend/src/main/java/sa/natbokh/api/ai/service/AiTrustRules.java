package sa.natbokh.api.ai.service;

import sa.natbokh.api.ai.config.AiProperties;
import sa.natbokh.api.ai.model.AiDishStatus;

/**
 * Pure rules (no Spring, no DB) for promoting or pulling back saved AI dishes.
 *
 * - A completion counts only when the user reached the last step AND spent a realistic
 *   time ({@link #isRealCompletion}).
 * - PENDING → TRUSTED: enough real completions and at least as many 👍 as 👎.
 * - PENDING/TRUSTED → REJECTED: enough 👎 and more 👎 than 👍.
 * - Statuses chosen by the admin (locked) never change automatically.
 */
public final class AiTrustRules {

    private AiTrustRules() {
    }

    public static int minSeconds(AiProperties.Trust trust, int totalStepSeconds) {
        return (int) Math.max(trust.minSeconds(), Math.round(totalStepSeconds * trust.minTimeFraction()));
    }

    public static boolean isRealCompletion(AiProperties.Trust trust, boolean completed, int seconds,
                                           int totalStepSeconds) {
        return completed && seconds >= minSeconds(trust, totalStepSeconds);
    }

    public static AiDishStatus decide(AiProperties.Trust trust, AiDishStatus current, boolean adminLocked,
                                      int completions, int likes, int dislikes) {
        if (adminLocked) {
            return current;
        }
        boolean rejected = dislikes >= Math.max(1, trust.dislikesToReject()) && dislikes > likes;
        return switch (current) {
            case PENDING -> rejected ? AiDishStatus.REJECTED
                    : completions >= Math.max(1, trust.completionsToTrust()) && likes >= dislikes
                    ? AiDishStatus.TRUSTED
                    : AiDishStatus.PENDING;
            case TRUSTED -> rejected ? AiDishStatus.REJECTED : AiDishStatus.TRUSTED;
            case REJECTED, HIDDEN -> current;
        };
    }
}
