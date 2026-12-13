package sa.natbokh.api.ai.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.config.AiQuotaProperties;
import sa.natbokh.api.ai.exception.AiQuotaExceededException;
import sa.natbokh.api.ai.repository.AiQuotaRepository;
import sa.natbokh.api.settings.service.SettingsService;

import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.concurrent.ThreadLocalRandom;
import java.util.function.Supplier;
import java.util.regex.Pattern;

/**
 * Daily AI requests per phone (and per network address as a backstop).
 * {@link AiSuggestionService} only takes a request from the quota when it really
 * calls an AI service; saved and cached answers are free.
 */
@Service
public class AiQuotaService {

    private static final Logger log = LoggerFactory.getLogger(AiQuotaService.class);
    private static final Pattern DEVICE_ID = Pattern.compile("[A-Za-z0-9_-]{8,64}");
    static final String LIMIT_MESSAGE = "خلصت اقتراحات الذكاء الاصطناعي بتاعة النهارده، ارجع بكرة ✨";

    private final AiQuotaRepository store;
    /** Read on every request: the admin can change the limits without a restart. */
    private final Supplier<AiQuotaProperties> settings;
    private final Clock clock;

    @Autowired
    public AiQuotaService(AiQuotaRepository store, SettingsService settings) {
        this(store, () -> settings.current().quota(), Clock.systemUTC());
    }

    AiQuotaService(AiQuotaRepository store, Supplier<AiQuotaProperties> settings, Clock clock) {
        this.store = store;
        this.settings = settings;
        this.clock = clock;
    }

    private ZoneId zone() {
        try {
            return ZoneId.of(settings.get().zone());
        } catch (RuntimeException e) {
            return ZoneId.of("Africa/Cairo");
        }
    }

    /** One caller (phone + address) for one request. */
    public AiSuggestionService.QuotaGate gate(String deviceId, String ip) {
        String device = deviceId != null && DEVICE_ID.matcher(deviceId).matches() ? "d:" + deviceId : null;
        String address = ip == null || ip.isBlank() ? null : "ip:" + (ip.length() > 60 ? ip.substring(0, 60) : ip);
        return new Gate(device, address);
    }

    private LocalDate today() {
        return LocalDate.now(clock.withZone(zone()));
    }

    private final class Gate implements AiSuggestionService.QuotaGate {
        private final String device;
        private final String address;

        Gate(String device, String address) {
            this.device = device;
            this.address = address;
        }

        @Override
        public int consume() {
            LocalDate day = today();
            if (ThreadLocalRandom.current().nextInt(200) == 0) {
                cleanup(day);
            }
            AiQuotaProperties props = settings.get();
            // Without a device id, the address gets the per-phone limit.
            int deviceLimit = props.deviceDailyLimit();
            if (device != null) {
                int used = store.tryIncrement(device, day, deviceLimit);
                if (used < 0) {
                    throw new AiQuotaExceededException(LIMIT_MESSAGE);
                }
                if (address != null && store.tryIncrement(address, day, props.ipDailyLimit()) < 0) {
                    store.decrement(device, day);
                    throw new AiQuotaExceededException(LIMIT_MESSAGE);
                }
                return Math.max(0, deviceLimit - used);
            }
            if (address == null) {
                return deviceLimit; // nothing to count by (local tests)
            }
            int used = store.tryIncrement(address, day, deviceLimit);
            if (used < 0) {
                throw new AiQuotaExceededException(LIMIT_MESSAGE);
            }
            return Math.max(0, deviceLimit - used);
        }

        @Override
        public void refund() {
            LocalDate day = today();
            if (device != null) {
                store.decrement(device, day);
            }
            if (address != null) {
                store.decrement(address, day);
            }
        }

        @Override
        public int remaining() {
            AiQuotaProperties props = settings.get();
            String key = device != null ? device : address;
            if (key == null) {
                return props.deviceDailyLimit();
            }
            try {
                return Math.max(0, props.deviceDailyLimit() - store.used(key, today()));
            } catch (RuntimeException e) {
                return props.deviceDailyLimit();
            }
        }
    }

    private void cleanup(LocalDate today) {
        try {
            store.deleteBefore(today.minusDays(7));
        } catch (RuntimeException e) {
            log.warn("Could not clean old AI usage: {}", e.toString());
        }
    }
}
