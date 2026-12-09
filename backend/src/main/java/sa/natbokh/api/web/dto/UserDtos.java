package sa.natbokh.api.web.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import sa.natbokh.api.web.dto.Dtos.DishDto;

import java.time.Instant;
import java.util.List;

public final class UserDtos {

    private UserDtos() {
    }

    public record LoginRequest(@NotBlank @Size(max = 30) String phone, @Size(max = 60) String name) {
    }

    public record UserDto(String phone, String name) {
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
