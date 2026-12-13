package sa.natbokh.api.images.controller;

import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import sa.natbokh.api.images.dto.ImageDtos.ImageUploadDto;
import sa.natbokh.api.images.service.ImageStorage;

/** Photo uploads from the admin web app. Role ADMIN (SecurityConfig). */
@RestController
@RequestMapping("/api/v1/admin")
public class AdminImageController {

    private final ImageStorage images;

    public AdminImageController(ImageStorage images) {
        this.images = images;
    }

    /**
     * Uploads a photo (JPG/PNG/WebP, up to 5 MB) into the images folder and returns its address.
     * The admin then saves that address with the dish, ingredient or category; a replaced photo
     * is deleted from the folder at that point. {@code kind}: dish, ingredient or category.
     */
    @PostMapping(path = "/images", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public ImageUploadDto uploadImage(@RequestParam String kind, @RequestPart("file") MultipartFile file) {
        return new ImageUploadDto(images.save(kind, file));
    }
}
