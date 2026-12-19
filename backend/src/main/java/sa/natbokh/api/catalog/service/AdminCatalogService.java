package sa.natbokh.api.catalog.service;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.AdminIngredientDto;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.CategoryImageRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.DishRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.IngredientLine;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.IngredientRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.StatsDto;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.StepLine;
import sa.natbokh.api.catalog.dto.CatalogDtos.CategoryDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.model.Dish;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.repository.DishRepository;
import sa.natbokh.api.catalog.repository.IngredientRepository;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.ConflictException;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.images.repository.CategoryImageRepository;
import sa.natbokh.api.images.service.ImageStorage;

import java.util.ArrayList;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/** Create / update / delete for the admin web app. */
@Service
@Transactional
public class AdminCatalogService {

    private final DishRepository dishes;
    private final IngredientRepository ingredients;
    private final ImageStorage images;
    private final CategoryImageRepository categoryImages;

    private final java.security.SecureRandom random = new java.security.SecureRandom();

    @PersistenceContext
    private EntityManager em;

    public AdminCatalogService(DishRepository dishes, IngredientRepository ingredients, ImageStorage images,
                        CategoryImageRepository categoryImages) {
        this.dishes = dishes;
        this.ingredients = ingredients;
        this.images = images;
        this.categoryImages = categoryImages;
    }

    // ------------------------------------------------------------------
    // Category pictures (أقسام المكونات)
    // ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories() {
        return categoryImages.all().entrySet().stream()
                .map(e -> new CategoryDto(e.getKey(), e.getValue()))
                .toList();
    }

    public CategoryDto setCategoryImage(String code, CategoryImageRequest req) {
        if (!CategoryImageRepository.CODES.contains(code)) {
            throw new NotFoundException("Category not found: " + code);
        }
        String image = blankToNull(req.image());
        String old = categoryImages.find(code).orElse(null);
        categoryImages.set(code, image);
        images.replaced(old, image);
        return new CategoryDto(code, image);
    }

    // ------------------------------------------------------------------
    // Stats
    // ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public StatsDto stats() {
        Map<Meal, Long> perMeal = new EnumMap<>(Meal.class);
        for (Meal m : Meal.values()) {
            perMeal.put(m, 0L);
        }
        for (Object[] row : dishes.countActiveByMeal()) {
            perMeal.put((Meal) row[0], (Long) row[1]);
        }
        return new StatsDto(dishes.count(), dishes.countByActiveTrue(), ingredients.count(), perMeal);
    }

    // ------------------------------------------------------------------
    // Ingredients
    // ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<AdminIngredientDto> listIngredients() {
        Map<Long, Long> usage = new HashMap<>();
        for (Object[] row : ingredients.countDishesPerIngredient()) {
            usage.put((Long) row[0], (Long) row[1]);
        }
        return ingredients.findAllByOrderBySortOrderAsc().stream()
                .map(i -> toAdminDto(i, usage.getOrDefault(i.getId(), 0L)))
                .toList();
    }

    public AdminIngredientDto createIngredient(IngredientRequest req) {
        String name = req.name().trim();
        if (ingredients.findByName(name).isPresent()) {
            throw new ConflictException("المكون \"" + name + "\" موجود بالفعل");
        }
        Ingredient i = new Ingredient(name);
        apply(i, req);
        return toAdminDto(ingredients.save(i), 0);
    }

    public AdminIngredientDto updateIngredient(Long id, IngredientRequest req) {
        Ingredient i = ingredients.findById(id)
                .orElseThrow(() -> new NotFoundException("Ingredient not found: " + id));
        String name = req.name().trim();
        ingredients.findByName(name)
                .filter(other -> !other.getId().equals(id))
                .ifPresent(other -> {
                    throw new ConflictException("المكون \"" + name + "\" موجود بالفعل");
                });
        i.setName(name);
        apply(i, req);
        return toAdminDto(i, ingredients.countRecipeLines(id));
    }

    public void deleteIngredient(Long id) {
        Ingredient i = ingredients.findById(id)
                .orElseThrow(() -> new NotFoundException("Ingredient not found: " + id));
        long lines = ingredients.countRecipeLines(id);
        long steps = ingredients.countStepUses(id);
        if (lines > 0 || steps > 0) {
            throw new ConflictException(
                    "مينفعش تمسح \"" + i.getName() + "\" لأنه مستخدم في " + lines
                            + " وصفة. شيله من الوصفات الأول.");
        }
        ingredients.delete(i);
        images.replaced(i.getImage(), null);
    }

    private void apply(Ingredient i, IngredientRequest req) {
        String image = blankToNull(req.image());
        images.replaced(i.getImage(), image);
        i.setImage(image);
        i.setEmoji(blankToNull(req.emoji()));
        i.setStaple(req.staple());
        i.setSelectable(req.selectable());
        i.setSortOrder(req.sortOrder());
        i.setCategory(blankToNull(req.category()));
        Set<String> aliases = new LinkedHashSet<>();
        if (req.aliases() != null) {
            for (String a : req.aliases()) {
                String t = a.trim();
                if (!t.isEmpty() && !t.equals(i.getName())) {
                    aliases.add(t);
                }
            }
        }
        i.replaceAliases(aliases);
    }

    private static AdminIngredientDto toAdminDto(Ingredient i, long usedInDishes) {
        return new AdminIngredientDto(
                i.getId(), i.getName(), i.getEmoji(), i.isStaple(), i.isSelectable(),
                i.getSortOrder(), i.getAliases().stream().sorted().toList(), usedInDishes, i.getCategory(),
                i.getImage());
    }

    // ------------------------------------------------------------------
    // Dishes
    // ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<DishDto> listDishes() {
        return dishes.findAllByOrderByName().stream().map(CatalogService::toDto).toList();
    }

    @Transactional(readOnly = true)
    public DishDto getDish(String id) {
        return CatalogService.toDto(findDish(id));
    }

    public DishDto createDish(DishRequest req) {
        String id = req.id() == null || req.id().isBlank() ? newDishId() : req.id();
        if (dishes.existsById(id)) {
            throw new ConflictException("فيه أكلة بالكود \"" + id + "\" بالفعل");
        }
        Dish dish = new Dish(id);
        applyFields(dish, req);
        addLines(dish, req);
        // persist (not save/merge): the id is set by us, so Spring Data would
        // otherwise treat the new dish as an existing row.
        em.persist(dish);
        em.flush();
        return CatalogService.toDto(dish);
    }

    public DishDto updateDish(String id, DishRequest req) {
        if (req.id() != null && !req.id().isBlank() && !id.equals(req.id())) {
            throw new BadRequestException("كود الأكلة مينفعش يتغير بعد إنشائها");
        }
        Dish dish = findDish(id);
        applyFields(dish, req);

        // Replace recipe lines and steps. Flush the deletes first: Hibernate
        // runs inserts before deletes, which would hit the unique constraints
        // on (dish_id, ingredient_id) and (dish_id, sort_order).
        dish.getIngredients().clear();
        dish.getSteps().clear();
        em.flush();

        addLines(dish, req);
        em.flush(); // new lines are inserted via cascade
        return CatalogService.toDto(dish);
    }

    /** A new dish's code: "dish-" and 8 random letters/digits (the admin never types it). */
    private String newDishId() {
        String chars = "abcdefghijkmnpqrstuvwxyz23456789";
        for (int attempt = 0; attempt < 20; attempt++) {
            StringBuilder id = new StringBuilder("dish-");
            for (int i = 0; i < 8; i++) {
                id.append(chars.charAt(random.nextInt(chars.length())));
            }
            if (!dishes.existsById(id.toString())) {
                return id.toString();
            }
        }
        throw new IllegalStateException("Could not find a free dish code");
    }

    public DishDto setActive(String id, boolean active) {
        Dish dish = findDish(id);
        dish.setActive(active);
        return CatalogService.toDto(dish);
    }

    public void deleteDish(String id) {
        Dish dish = findDish(id);
        dishes.delete(dish);
        images.replaced(dish.getCardImage(), null);
        images.replaced(dish.getHeroImage(), null);
    }

    private Dish findDish(String id) {
        return dishes.findById(id).orElseThrow(() -> new NotFoundException("Dish not found: " + id));
    }

    private void applyFields(Dish dish, DishRequest req) {
        String card = blankToNull(req.cardImage());
        String hero = blankToNull(req.heroImage());
        images.replaced(dish.getCardImage(), card);
        images.replaced(dish.getHeroImage(), hero);
        dish.setName(req.name().trim());
        dish.setSubtitle(blankToNull(req.subtitle()));
        dish.setMinutes(req.minutes());
        dish.setLevel(req.level().trim());
        dish.setBaseServings(req.baseServings());
        dish.setCardColor(req.cardColor().toUpperCase());
        dish.setBaseColor(req.baseColor().toUpperCase());
        dish.setToppingColor(req.toppingColor().toUpperCase());
        dish.setCardImage(card);
        dish.setHeroImage(hero);
        dish.setActive(req.active());
        dish.replaceMoods(req.moods() == null ? Set.of() : req.moods());
        dish.replaceMeals(req.meals());
        if (req.aliases() != null) {
            dish.replaceAliases(cleanAliases(req.name(), req.aliases()));
        }
    }

    /**
     * Adds another name to one of our dishes ("دي نفس أكلة…" on an AI dish). Nothing changes when
     * the dish already has it (spelling ignored).
     */
    public DishDto addAlias(String dishId, String alias) {
        Dish dish = findDish(dishId);
        java.util.List<String> all = new java.util.ArrayList<>(dish.getAliases());
        all.add(alias);
        dish.replaceAliases(cleanAliases(dish.getName(), all));
        return CatalogService.toDto(dish);
    }

    /** Trimmed, no blanks, no duplicates (spelling ignored), and not the dish's own name. */
    static java.util.List<String> cleanAliases(String name, java.util.Collection<String> aliases) {
        java.util.Set<String> seen = new java.util.HashSet<>();
        seen.add(sa.natbokh.api.common.text.DishNames.key(name));
        java.util.List<String> out = new java.util.ArrayList<>();
        for (String a : aliases) {
            String clean = a == null ? "" : a.strip().replaceAll("\\s+", " ");
            if (clean.length() > 120) {
                clean = clean.substring(0, 120).strip();
            }
            if (!clean.isEmpty() && seen.add(sa.natbokh.api.common.text.DishNames.key(clean))) {
                out.add(clean);
            }
        }
        return out;
    }

    /** Resolves ingredient names and adds recipe lines + steps in order. */
    private void addLines(Dish dish, DishRequest req) {
        Set<String> names = new HashSet<>();
        Set<String> duplicates = new LinkedHashSet<>();
        for (IngredientLine line : req.ingredients()) {
            if (!names.add(line.name().trim())) {
                duplicates.add(line.name().trim());
            }
        }
        if (!duplicates.isEmpty()) {
            throw new BadRequestException("مكونات متكررة في الوصفة: " + String.join("، ", duplicates));
        }
        for (StepLine step : req.steps()) {
            if (step.uses() != null) {
                step.uses().forEach(u -> names.add(u.trim()));
            }
        }

        Map<String, Ingredient> byName = ingredients.findByNameIn(names).stream()
                .collect(Collectors.toMap(Ingredient::getName, Function.identity()));
        List<String> unknown = names.stream().filter(n -> !byName.containsKey(n)).sorted().toList();
        if (!unknown.isEmpty()) {
            throw new BadRequestException(
                    "مكونات مش موجودة، ضيفها في صفحة المكونات الأول: " + String.join("، ", unknown));
        }

        for (IngredientLine line : req.ingredients()) {
            dish.addIngredient(byName.get(line.name().trim()), line.qty(), line.unit().trim());
        }
        for (StepLine step : req.steps()) {
            List<Ingredient> uses = new ArrayList<>();
            if (step.uses() != null) {
                new LinkedHashSet<>(step.uses()).forEach(u -> uses.add(byName.get(u.trim())));
            }
            dish.addStep(step.text().trim(), step.seconds(), uses);
        }
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.trim();
    }
}
