package sa.natbokh.api.images.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;
import sa.natbokh.api.common.exception.BadRequestException;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.Optional;
import java.util.regex.Pattern;

/**
 * Photos uploaded from the admin, kept as files in {@code app.images.dir} (never in the database).
 * Each upload gets a new random name, so a URL never changes content and can be cached forever.
 * The database only stores the address, e.g. {@code /api/v1/images/dish-Ab12Cd34Ef56.jpg}.
 */
@Service
public class ImageStorage {

    private static final Logger log = LoggerFactory.getLogger(ImageStorage.class);

    public static final String URL_PREFIX = "/api/v1/images/";
    public static final long MAX_BYTES = 5 * 1024 * 1024;

    /** What a stored file name looks like; anything else is refused (no path tricks). */
    private static final Pattern NAME = Pattern.compile("^(dish|ingredient|category)-[A-Za-z0-9_-]{16}\\.(jpg|png|webp)$");
    private static final Pattern KIND = Pattern.compile("^(dish|ingredient|category)$");

    private final Path dir;
    private final SecureRandom random = new SecureRandom();

    public ImageStorage(@Value("${app.images.dir:./data/images}") String dir) {
        this.dir = Path.of(dir).toAbsolutePath().normalize();
        try {
            Files.createDirectories(this.dir);
        } catch (IOException e) {
            throw new UncheckedIOException("Can't create the images folder " + this.dir, e);
        }
        log.info("Images folder: {}", this.dir);
    }

    /** Saves an uploaded JPEG, PNG or WebP and returns its address for the database. */
    public String save(String kind, MultipartFile file) {
        if (kind == null || !KIND.matcher(kind).matches()) {
            throw new BadRequestException("نوع الصورة مش معروف");
        }
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("اختار صورة الأول");
        }
        if (file.getSize() > MAX_BYTES) {
            throw new BadRequestException("الصورة كبيرة قوي، أقصى حاجة ٥ ميجا");
        }
        try (InputStream in = file.getInputStream()) {
            return store(kind, in.readAllBytes());
        } catch (IOException e) {
            throw new BadRequestException("مش قادرين نقرا الصورة");
        }
    }

    /** Saves a downloaded JPEG, PNG or WebP (e.g. a Pixabay photo) and returns its address. */
    public String save(String kind, byte[] image) {
        if (kind == null || !KIND.matcher(kind).matches()) {
            throw new IllegalArgumentException("Unknown image kind " + kind);
        }
        if (image == null || image.length == 0 || image.length > MAX_BYTES) {
            throw new BadRequestException("الصورة فاضية أو كبيرة قوي");
        }
        return store(kind, image);
    }

    private String store(String kind, byte[] image) {
        byte[] head = java.util.Arrays.copyOf(image, Math.min(12, image.length));
        String ext = sniff(head)
                .orElseThrow(() -> new BadRequestException("الصورة لازم تكون JPG أو PNG أو WebP"));
        byte[] bytes = new byte[12];
        random.nextBytes(bytes);
        String name = kind + "-" + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes) + "." + ext;
        Path target = dir.resolve(name);
        try {
            Path tmp = Files.createTempFile(dir, ".upload-", ".tmp");
            Files.write(tmp, image);
            Files.move(tmp, target, StandardCopyOption.ATOMIC_MOVE);
        } catch (IOException e) {
            throw new UncheckedIOException("Can't save image " + name, e);
        }
        return URL_PREFIX + name;
    }

    /** The file behind a stored name, if it exists. */
    public Optional<Path> find(String name) {
        if (name == null || !NAME.matcher(name).matches()) {
            return Optional.empty();
        }
        Path p = dir.resolve(name);
        return Files.isRegularFile(p) ? Optional.of(p) : Optional.empty();
    }

    /**
     * Deletes an uploaded photo that is no longer used. Addresses that aren't ours
     * (bundled "assets/…" pictures, empty values) are ignored.
     */
    public void deleteIfUploaded(String address) {
        if (address == null || !address.startsWith(URL_PREFIX)) {
            return;
        }
        find(address.substring(URL_PREFIX.length())).ifPresent(p -> {
            try {
                Files.deleteIfExists(p);
            } catch (IOException e) {
                log.warn("Couldn't delete old image {}: {}", p, e.getMessage());
            }
        });
    }

    /**
     * Deletes the old photo when it was replaced by a different one (or removed). Inside a
     * transaction it waits for the commit, so a failed save never loses the photo still in use.
     */
    public void replaced(String oldAddress, String newAddress) {
        if (oldAddress == null || oldAddress.equals(newAddress)) {
            return;
        }
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    deleteIfUploaded(oldAddress);
                }
            });
        } else {
            deleteIfUploaded(oldAddress);
        }
    }

    /** File type from the first bytes, not from the name the browser sent. */
    static Optional<String> sniff(byte[] h) {
        if (h.length >= 3 && (h[0] & 0xFF) == 0xFF && (h[1] & 0xFF) == 0xD8 && (h[2] & 0xFF) == 0xFF) {
            return Optional.of("jpg");
        }
        if (h.length >= 8 && (h[0] & 0xFF) == 0x89 && h[1] == 'P' && h[2] == 'N' && h[3] == 'G') {
            return Optional.of("png");
        }
        if (h.length >= 12 && h[0] == 'R' && h[1] == 'I' && h[2] == 'F' && h[3] == 'F'
                && h[8] == 'W' && h[9] == 'E' && h[10] == 'B' && h[11] == 'P') {
            return Optional.of("webp");
        }
        return Optional.empty();
    }
}
