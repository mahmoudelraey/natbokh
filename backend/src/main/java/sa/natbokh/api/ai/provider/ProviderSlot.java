package sa.natbokh.api.ai.provider;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.concurrent.Semaphore;

/**
 * A provider plus its free-quota bookkeeping:
 * - paused after a 429 until Retry-After has passed,
 * - optional daily request limit (UTC day),
 * - max parallel requests (keep 1 for a local Ollama).
 */
public class ProviderSlot {

    private final AiProvider provider;
    private final int dailyLimit;
    private final int maxTokens;
    private final Semaphore running;
    private final Clock clock;

    private Instant pausedUntil = Instant.EPOCH;
    private LocalDate day;
    private int usedToday;

    public ProviderSlot(AiProvider provider, int dailyLimit, int maxConcurrent, int maxTokens, Clock clock) {
        this.provider = provider;
        this.dailyLimit = Math.max(0, dailyLimit);
        this.maxTokens = maxTokens;
        this.running = new Semaphore(Math.max(1, maxConcurrent));
        this.clock = clock;
        this.day = LocalDate.now(clock.withZone(ZoneOffset.UTC));
    }

    public AiProvider provider() {
        return provider;
    }

    public int maxTokens() {
        return maxTokens;
    }

    /** Null when the provider can take a request now, otherwise the reason it is skipped. */
    public synchronized String unavailableReason() {
        if (!provider.isConfigured()) {
            return "مش متظبط (مفيش API key أو موديل)";
        }
        Instant now = clock.instant();
        if (now.isBefore(pausedUntil)) {
            return "خلص الحد المجاني، هيرجع بعد " + minutes(Duration.between(now, pausedUntil)) + " دقيقة";
        }
        rollDay();
        if (dailyLimit > 0 && usedToday >= dailyLimit) {
            return "خلص الحد اليومي (" + dailyLimit + ")";
        }
        return null;
    }

    /** Reserves one request. False when paused, over the daily limit, or already busy. */
    public synchronized boolean tryAcquire() {
        if (unavailableReason() != null || !running.tryAcquire()) {
            return false;
        }
        usedToday++;
        return true;
    }

    public void release() {
        running.release();
    }

    public synchronized void pause(Duration wait) {
        Instant until = clock.instant().plus(wait);
        if (until.isAfter(pausedUntil)) {
            pausedUntil = until;
        }
    }

    public synchronized int usedToday() {
        rollDay();
        return usedToday;
    }

    private void rollDay() {
        LocalDate today = LocalDate.now(clock.withZone(ZoneOffset.UTC));
        if (!today.equals(day)) {
            day = today;
            usedToday = 0;
        }
    }

    private static long minutes(Duration d) {
        return Math.max(1, (d.toSeconds() + 59) / 60);
    }
}
