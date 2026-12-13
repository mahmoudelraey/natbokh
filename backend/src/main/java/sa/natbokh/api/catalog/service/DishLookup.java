package sa.natbokh.api.catalog.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.NotFoundException;

import java.util.Optional;

/**
 * Finds a dish anyone may open: the catalog, or an AI dish that isn't rejected.
 * Used for "وصفاتي", "المفضلة", ratings and shared links.
 */
@Component
public class DishLookup {

    static final int MAX_DISH_JSON = 30_000;

    private final CatalogService catalog;
    private final AiDishRepository aiDishes;
    private final ObjectMapper json;

    public DishLookup(CatalogService catalog, AiDishRepository aiDishes, ObjectMapper json) {
        this.catalog = catalog;
        this.aiDishes = aiDishes;
        this.json = json;
    }

    public Optional<DishDto> find(String id) {
        if (id == null || id.isBlank() || id.length() > 80) {
            return Optional.empty();
        }
        try {
            return Optional.of(catalog.getDish(id));
        } catch (NotFoundException e) {
            return aiDishes.find(id)
                    .filter(d -> d.status() != AiDishStatus.REJECTED)
                    .map(AiDishRepository.StoredDish::dish);
        }
    }

    /** True when the dish was an AI dish the admin or the users rejected, or was removed. */
    public boolean goneForGood(String id) {
        return !id.startsWith("ai-") || aiDishes.find(id).isPresent();
    }

    /**
     * The recipe on the server, else the app's copy of an AI dish the server never saved
     * (only for "ai-" ids). 404 otherwise.
     */
    public DishDto resolve(String dishId, DishDto clientDish) {
        if (dishId == null || dishId.isBlank() || dishId.length() > 80) {
            throw new BadRequestException("الأكلة مش معروفة");
        }
        return find(dishId)
                .or(() -> Optional.ofNullable(clientDish)
                        .filter(d -> dishId.equals(d.id()) && dishId.startsWith("ai-")))
                .orElseThrow(() -> new NotFoundException("الأكلة مش موجودة"));
    }

    /** The live recipe when there is one, else the saved copy of an AI dish the server never kept. */
    public Optional<DishDto> currentOrCopy(String dishId, String copyJson) {
        Optional<DishDto> live = find(dishId);
        if (live.isPresent() || goneForGood(dishId)) {
            return live;
        }
        return fromJson(copyJson);
    }

    public Optional<DishDto> fromJson(String s) {
        try {
            return Optional.ofNullable(s == null ? null : json.readValue(s, DishDto.class));
        } catch (JsonProcessingException e) {
            return Optional.empty();
        }
    }

    public String toJson(DishDto dish) {
        try {
            String s = json.writeValueAsString(dish);
            if (s.length() > MAX_DISH_JSON) {
                throw new BadRequestException("الوصفة كبيرة قوي");
            }
            return s;
        } catch (JsonProcessingException e) {
            throw new BadRequestException("الوصفة مش مفهومة");
        }
    }

    public static String nameOf(DishDto dish) {
        String name = dish.name() == null || dish.name().isBlank() ? "أكلة" : dish.name().strip();
        return name.length() > 120 ? name.substring(0, 120) : name;
    }
}
