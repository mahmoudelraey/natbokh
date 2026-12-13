package sa.natbokh.api.user.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.time.Instant;
import java.util.List;

public final class UserDtos {

    private UserDtos() {
    }

    /** The old mobile-number login (now refused with a message to update the app). */
    public record LoginRequest(@Size(max = 30) String phone, @Size(max = 60) String name) {
    }

    /** {@code idToken}: from "Sign in with Google" on the phone. */
    public record GoogleLoginRequest(@NotBlank @Size(max = 4096) String idToken) {
    }

    /** {@code phone} only on accounts from the old mobile-number login. */
    public record UserDto(String phone, String name, String email, String photoUrl) {
    }

    public record LoginResponse(String token, UserDto user) {
    }

    /** {@code dish} is only needed for an AI dish the server didn't save. */
    public record CookedRequest(@NotBlank @Size(max = 80) String dishId, DishDto dish) {
    }

    public record CookedDto(long id, String dishId, String dishName, Instant cookedAt, DishDto dish) {
    }

    public record HistoryDto(List<CookedDto> items) {
    }

    /** "الأكتر طبخاً النهارده": {@code cooks} = how many people cooked it today. */
    public record TrendingDto(DishDto dish, int cooks) {
    }
}
