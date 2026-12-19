package sa.natbokh.api.catalog.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.model.AiJob;
import sa.natbokh.api.ai.repository.AiDishRepository;
import sa.natbokh.api.catalog.dto.CatalogDtos.CategoryDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.CookStepDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.IngredientDto;
import sa.natbokh.api.catalog.model.CookStep;
import sa.natbokh.api.catalog.model.Dish;
import sa.natbokh.api.catalog.model.DishIngredient;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.repository.DishRepository;
import sa.natbokh.api.catalog.repository.IngredientRepository;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.common.text.DishNames;
import sa.natbokh.api.images.repository.CategoryImageRepository;
import sa.natbokh.api.photos.service.DishPhotoLibrary;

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
    private final AiDishRepository aiDishes;
    private final CategoryImageRepository categoryImages;
    private final DishPhotoLibrary library;

    public CatalogService(DishRepository dishes, IngredientRepository ingredients, AiDishRepository aiDishes,
                          CategoryImageRepository categoryImages, DishPhotoLibrary library) {
        this.library = library;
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

    /**
     * Our own dishes, plus AI dishes that users (or the admin) made TRUSTED. A dish with no
     * uploaded photo shows the library photo of the same dish, if there is one.
     */
    public List<DishDto> listDishes() {
        List<DishDto> out = new ArrayList<>(ownDishes());
        // An AI dish with the same name as one of ours (e.g. an old AI "ملوخية") isn't shown twice.
        DishNames.Index<DishDto> ours = DishNames.index(ownDishes());
        trustedAiDishes().stream()
                .filter(d -> !ours.has(d.name()))
                .forEach(out::add);
        return out;
    }

    /** Only our own (catalog) dishes, without AI dishes. */
    public List<DishDto> ownDishes() {
        return dishes.findByActiveTrueOrderByName().stream()
                .map(CatalogService::toDto)
                .map(library::withPhoto)
                .toList();
    }

    public DishDto getDish(String id) {
        return dishes.findByIdAndActiveTrue(id)
                .map(CatalogService::toDto)
                .map(library::withPhoto)
                .or(() -> aiDishes.find(id)
                        .filter(d -> d.status() == sa.natbokh.api.ai.model.AiDishStatus.TRUSTED)
                        .map(AiDishRepository.StoredDish::dish))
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
                d.isActive(),
                null,
                null,
                d.getAliases().stream().sorted().toList());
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
