package sa.natbokh.api.service;

import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.ai.AiDishStore;
import sa.natbokh.api.domain.CookStep;
import sa.natbokh.api.domain.Dish;
import sa.natbokh.api.domain.DishIngredient;
import sa.natbokh.api.domain.Ingredient;
import sa.natbokh.api.images.CategoryImageStore;
import sa.natbokh.api.repository.DishRepository;
import sa.natbokh.api.repository.IngredientRepository;
import sa.natbokh.api.web.dto.Dtos.CategoryDto;
import sa.natbokh.api.web.dto.Dtos.CookStepDto;
import sa.natbokh.api.web.dto.Dtos.DishDto;
import sa.natbokh.api.web.dto.Dtos.DishIngredientDto;
import sa.natbokh.api.web.dto.Dtos.IngredientDto;

import java.util.ArrayList;
import java.util.EnumSet;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
public class CatalogService {

    private static final Logger log = LoggerFactory.getLogger(CatalogService.class);

    private final DishRepository dishes;
    private final IngredientRepository ingredients;
    private final AiDishStore aiDishes;
    private final CategoryImageStore categoryImages;

    public CatalogService(DishRepository dishes, IngredientRepository ingredients, AiDishStore aiDishes,
                          CategoryImageStore categoryImages) {
        this.dishes = dishes;
        this.ingredients = ingredients;
        this.aiDishes = aiDishes;
        this.categoryImages = categoryImages;
    }

    /** Ingredient groups and their uploaded pictures, in the order shown on Home. */
    public List<CategoryDto> listCategories() {
        return categoryImages.all().entrySet().stream()
                .map(e -> new CategoryDto(e.getKey(), e.getValue()))
                .toList();
    }

    public List<IngredientDto> listIngredients() {
        return ingredients.findAllByOrderBySortOrderAsc().stream()
                .map(CatalogService::toDto)
                .toList();
    }

    public Set<String> stapleNames() {
        return ingredients.findAllByOrderBySortOrderAsc().stream()
                .filter(Ingredient::isStaple)
                .map(Ingredient::getName)
                .collect(Collectors.toSet());
    }

    /** Our own dishes, plus AI dishes that users (or the admin) made TRUSTED. */
    public List<DishDto> listDishes() {
        List<DishDto> out = new ArrayList<>(dishes.findByActiveTrueOrderByName().stream()
                .map(CatalogService::toDto)
                .toList());
        out.addAll(trustedAiDishes());
        return out;
    }

    public DishDto getDish(String id) {
        return dishes.findByIdAndActiveTrue(id)
                .map(CatalogService::toDto)
                .or(() -> aiDishes.find(id)
                        .filter(d -> d.status() == sa.natbokh.api.ai.AiDishStatus.TRUSTED)
                        .map(AiDishStore.StoredDish::dish))
                .orElseThrow(() -> new NotFoundException("Dish not found: " + id));
    }

    private List<DishDto> trustedAiDishes() {
        try {
            return aiDishes.findTrusted();
        } catch (RuntimeException e) {
            log.warn("Could not read trusted AI dishes: {}", e.toString());
            return List.of();
        }
    }

    static IngredientDto toDto(Ingredient i) {
        return new IngredientDto(
                i.getName(),
                i.getEmoji(),
                i.isStaple(),
                i.isSelectable(),
                i.getAliases().stream().sorted().toList(),
                i.getCategory(),
                i.getImage());
    }

    static DishDto toDto(Dish d) {
        return new DishDto(
                d.getId(),
                d.getName(),
                d.getSubtitle(),
                d.getMinutes(),
                d.getLevel(),
                d.getBaseServings(),
                d.getMoods().isEmpty() ? Set.of() : EnumSet.copyOf(d.getMoods()),
                d.getMeals().isEmpty() ? Set.of() : EnumSet.copyOf(d.getMeals()),
                d.getCardColor(),
                d.getBaseColor(),
                d.getToppingColor(),
                d.getCardImage(),
                d.getHeroImage(),
                d.getIngredients().stream().map(CatalogService::toDto).toList(),
                d.getSteps().stream().map(CatalogService::toDto).toList(),
                d.isActive());
    }

    static DishIngredientDto toDto(DishIngredient di) {
        return new DishIngredientDto(
                di.getIngredient().getName(),
                di.getQty().doubleValue(),
                di.getUnit());
    }

    static CookStepDto toDto(CookStep s) {
        return new CookStepDto(
                s.getInstruction(),
                s.getSeconds(),
                s.getUses().stream().map(Ingredient::getName).toList());
    }
}
