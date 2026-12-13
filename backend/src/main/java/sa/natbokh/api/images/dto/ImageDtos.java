package sa.natbokh.api.images.dto;

/** Responses of the admin photo upload. */
public final class ImageDtos {

    private ImageDtos() {
    }

    public record ImageUploadDto(String url) {
    }
}
