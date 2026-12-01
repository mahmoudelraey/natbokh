package sa.natbokh.api.ai;

import java.time.LocalDate;

/** Daily counters per key ("d:<device>", "ip:<address>"). */
public interface AiQuotaStore {

    /** Adds one if the key is under {@code limit} today; returns the new count, or -1 when full. */
    int tryIncrement(String key, LocalDate day, int limit);

    void decrement(String key, LocalDate day);

    int used(String key, LocalDate day);

    void deleteBefore(LocalDate day);
}
