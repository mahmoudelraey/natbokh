package sa.natbokh.api.tts.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.CatalogService;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.settings.model.SettingsChangedEvent;
import sa.natbokh.api.settings.service.SettingsService;
import sa.natbokh.api.tts.client.AzureTtsClient;
import sa.natbokh.api.tts.client.TtsEngine;
import sa.natbokh.api.tts.config.TtsProperties;
import sa.natbokh.api.tts.exception.TtsUnavailableException;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.util.HexFormat;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

/**
 * The Egyptian voice for cook mode. Each sentence is generated <b>once</b> with Azure and
 * saved as an mp3; every later request (any user) gets the saved file. So the free monthly
 * quota is only spent on new dishes, never on repeats.
 *
 * When there's no key, the monthly budget is used up, or Azure fails, callers get
 * {@link TtsUnavailableException} and the app falls back to the phone's own voice.
 */
@Service
public class TtsService {

    private static final Logger log = LoggerFactory.getLogger(TtsService.class);
    private static final Duration PAUSE_AFTER_ERROR = Duration.ofMinutes(30);

    // Replaced when the admin changes the voice settings (no restart needed).
    private volatile TtsProperties props;
    private volatile TtsEngine engine;
    private final CatalogService catalog;
    private final AiDishRepository aiDishes;
    private final Path dir;
    private final Clock clock;
    private final Map<String, Object> locks = new ConcurrentHashMap<>();

    private YearMonth usageMonth;
    private long usedChars;
    private Instant pausedUntil = Instant.EPOCH;

    @Autowired
    public TtsService(SettingsService settings, CatalogService catalog, AiDishRepository aiDishes) {
        this(settings.current().tts(), engineFor(settings.current().tts()), catalog, aiDishes, Clock.systemUTC());
    }

    private static TtsEngine engineFor(TtsProperties props) {
        return props.isConfigured() ? new AzureTtsClient(props) : null;
    }

    /** New key, region, voice or budget from the admin: used from the next sentence on. */
    @EventListener
    public synchronized void onSettingsChanged(SettingsChangedEvent e) {
        TtsProperties next = e.after().tts();
        if (next.equals(props)) {
            return;
        }
        boolean engineChanged = !Objects.equals(next.key(), props.key()) || !Objects.equals(next.region(), props.region())
                || next.timeoutSeconds() != props.timeoutSeconds();
        props = next;
        if (engineChanged) {
            engine = engineFor(next);
            pausedUntil = Instant.EPOCH; // a new key gets a fresh chance
        }
        log.info("Server voice: {}", engine == null ? "off, phones use their own voice"
                : next.voice() + " in " + next.region() + ", " + next.monthlyCharLimit() + " chars/month");
    }

    TtsService(TtsProperties props, TtsEngine engine, CatalogService catalog, AiDishRepository aiDishes, Clock clock) {
        this.props = props;
        this.engine = engine;
        this.catalog = catalog;
        this.aiDishes = aiDishes;
        this.clock = clock;
        this.dir = Path.of(props.cacheDir());
        log.info("Server voice: {}", engine == null ? "off (no AZURE_SPEECH_KEY), phones use their own voice"
                : props.voice() + " in " + props.region() + ", " + props.monthlyCharLimit() + " chars/month");
    }

    /** Public status: whether new sentences can be generated right now. */
    public synchronized boolean available() {
        if (engine == null || clock.instant().isBefore(pausedUntil)) {
            return false;
        }
        loadUsage();
        return usedChars < props.monthlyCharLimit();
    }

    /** mp3 for one step of a dish (catalog, or an AI dish that isn't rejected). */
    public byte[] step(String dishId, int index) {
        DishDto dish = findDish(dishId);
        if (index < 0 || index >= dish.steps().size()) {
            throw new NotFoundException("Step not found");
        }
        return audio(SpeechText.step(dish, index));
    }

    public byte[] phrase(SpeechText.Phrase phrase) {
        return audio(phrase.text);
    }

    private DishDto findDish(String id) {
        try {
            return catalog.getDish(id);
        } catch (NotFoundException e) {
            // AI dishes are cooked before they are trusted.
            return aiDishes.find(id)
                    .filter(d -> d.status() != AiDishStatus.REJECTED)
                    .map(AiDishRepository.StoredDish::dish)
                    .orElseThrow(() -> e);
        }
    }

    /** Saved mp3 for this exact text and voice, or a new one (counted against the budget). */
    byte[] audio(String text) {
        String key = key(text);
        Path file = dir.resolve(key + ".mp3");
        Optional<byte[]> saved = read(file);
        if (saved.isPresent()) {
            return saved.get();
        }
        // One generation per sentence, even if many phones ask at the same moment.
        synchronized (locks.computeIfAbsent(key, k -> new Object())) {
            try {
                saved = read(file);
                if (saved.isPresent()) {
                    return saved.get();
                }
                TtsEngine voice = engine;
                reserve(text.length());
                byte[] mp3;
                try {
                    if (voice == null) {
                        throw new TtsUnavailableException("not configured");
                    }
                    mp3 = voice.synthesize(text);
                } catch (TtsUnavailableException e) {
                    refund(text.length());
                    pause(e.getMessage());
                    throw e;
                }
                write(file, mp3);
                return mp3;
            } finally {
                locks.remove(key);
            }
        }
    }

    private synchronized void reserve(int chars) {
        if (engine == null) {
            throw new TtsUnavailableException("not configured");
        }
        if (clock.instant().isBefore(pausedUntil)) {
            throw new TtsUnavailableException("paused after an error");
        }
        loadUsage();
        if (usedChars + chars > props.monthlyCharLimit()) {
            throw new TtsUnavailableException("monthly budget used");
        }
        usedChars += chars;
        saveUsage();
    }

    private synchronized void refund(int chars) {
        usedChars = Math.max(0, usedChars - chars);
        saveUsage();
    }

    private synchronized void pause(String reason) {
        pausedUntil = clock.instant().plus(PAUSE_AFTER_ERROR);
        log.warn("Server voice paused for {} min: {}", PAUSE_AFTER_ERROR.toMinutes(), reason);
    }

    // ---- monthly usage, kept in a small file next to the mp3s ----

    private Path usageFile(YearMonth month) {
        return dir.resolve("usage-" + month + ".txt");
    }

    private void loadUsage() {
        YearMonth now = YearMonth.now(clock.withZone(ZoneOffset.UTC));
        if (now.equals(usageMonth)) {
            return;
        }
        usageMonth = now;
        usedChars = 0;
        try {
            Path f = usageFile(now);
            if (Files.exists(f)) {
                usedChars = Long.parseLong(Files.readString(f).trim());
            }
        } catch (IOException | NumberFormatException e) {
            log.warn("Could not read TTS usage: {}", e.toString());
        }
    }

    private void saveUsage() {
        try {
            Files.createDirectories(dir);
            Files.writeString(usageFile(usageMonth), Long.toString(usedChars));
        } catch (IOException e) {
            log.warn("Could not save TTS usage: {}", e.toString());
        }
    }

    public synchronized long usedThisMonth() {
        loadUsage();
        return usedChars;
    }

    // ---- files ----

    private String key(String text) {
        try {
            MessageDigest sha = MessageDigest.getInstance("SHA-256");
            byte[] hash = sha.digest((props.voice() + "|" + props.rate() + "|" + text)
                    .getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash, 0, 16);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static Optional<byte[]> read(Path file) {
        try {
            return Files.exists(file) ? Optional.of(Files.readAllBytes(file)) : Optional.empty();
        } catch (IOException e) {
            return Optional.empty();
        }
    }

    private void write(Path file, byte[] mp3) {
        try {
            Files.createDirectories(dir);
            Path tmp = Files.createTempFile(dir, "tts", ".part");
            Files.write(tmp, mp3);
            Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
        } catch (IOException e) {
            // Still return the audio; it will just be generated again next time.
            log.warn("Could not save TTS audio: {}", e.toString());
        }
    }
}
