package sa.natbokh.api.admin.dto;

/** The signed-in admin. */
public final class AdminAccountDtos {

    private AdminAccountDtos() {
    }

    public record MeDto(String username) {
    }
}
