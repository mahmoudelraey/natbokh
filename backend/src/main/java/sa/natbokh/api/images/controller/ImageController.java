package sa.natbokh.api.images.controller;

import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.MediaTypeFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.images.service.ImageStorage;

import java.time.Duration;

/** Serves the uploaded photos to the app and the admin. Public, like the rest of the catalog. */
@RestController
public class ImageController {

    private final ImageStorage storage;

    public ImageController(ImageStorage storage) {
        this.storage = storage;
    }

    @GetMapping(ImageStorage.URL_PREFIX + "{name:.+}")
    public ResponseEntity<Resource> image(@PathVariable String name) {
        return storage.find(name)
                .map(p -> {
                    Resource file = new FileSystemResource(p);
                    MediaType type = MediaTypeFactory.getMediaType(file).orElse(MediaType.APPLICATION_OCTET_STREAM);
                    return ResponseEntity.ok()
                            // A name is never reused for other content: cache it for a year.
                            .cacheControl(CacheControl.maxAge(Duration.ofDays(365)).cachePublic().immutable())
                            .contentType(type)
                            .body(file);
                })
                .orElseGet(() -> ResponseEntity.notFound().build());
    }
}
