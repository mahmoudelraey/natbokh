package sa.natbokh.api.user.service;

import java.time.Clock;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * At most {@code max} logins per IP address per minute. With number-only login this
 * slows down anyone trying many numbers to look at other people's history.
 */
public class LoginRateLimiter {

    private static final long WINDOW_MS = 60_000;

    private final int max;
    private final Clock clock;
    private final Map<String, Deque<Long>> hits = new ConcurrentHashMap<>();

    public LoginRateLimiter(int max, Clock clock) {
        this.max = max;
        this.clock = clock;
    }

    /** True if this attempt is allowed (and counts it). */
    public boolean tryAcquire(String key) {
        long now = clock.millis();
        if (hits.size() > 10_000) {
            hits.entrySet().removeIf(e -> e.getValue().isEmpty() || e.getValue().peekLast() < now - WINDOW_MS);
        }
        Deque<Long> q = hits.computeIfAbsent(key, k -> new ArrayDeque<>());
        synchronized (q) {
            while (!q.isEmpty() && q.peekFirst() < now - WINDOW_MS) {
                q.pollFirst();
            }
            if (q.size() >= max) {
                return false;
            }
            q.addLast(now);
            return true;
        }
    }
}
