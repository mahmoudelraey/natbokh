package sa.natbokh.api.photos.controller;

import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.photos.service.DishPhotoLibrary;

import java.time.Duration;

/** Serves the dish photo library to the app. Public, like the other photos. */
@RestController
public class LibraryPhotoController {

    private final DishPhotoLibrary library;

    public LibraryPhotoController(DishPhotoLibrary library) {
        this.library = library;
    }

    @GetMapping(DishPhotoLibrary.URL_PREFIX + "{name}")
    public ResponseEntity<Resource> photo(@PathVariable String name) {
        return library.file(name)
                .<ResponseEntity<Resource>>map(file -> ResponseEntity.ok()
                        // A photo can be replaced under the same name in a new release: a week, not forever.
                        .cacheControl(CacheControl.maxAge(Duration.ofDays(7)).cachePublic())
                        .contentType(MediaType.IMAGE_JPEG)
                        .body(file))
                .orElseGet(() -> ResponseEntity.notFound().build());
    }
}
