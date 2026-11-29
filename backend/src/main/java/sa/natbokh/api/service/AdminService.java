package sa.natbokh.api.service;

import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.domain.Dish;
import sa.natbokh.api.domain.Ingredient;
import sa.natbokh.api.domain.Meal;
import sa.natbokh.api.repository.DishRepository;
import sa.natbokh.api.repository.IngredientRepository;
import sa.natbokh.api.web.dto.AdminDtos.AdminIngredientDto;
import sa.natbokh.api.web.dto.AdminDtos.DishRequest;
import sa.natbokh.api.web.dto.AdminDtos.IngredientLine;
import sa.natbokh.api.web.dto.AdminDtos.IngredientRequest;
import sa.natbokh.api.web.dto.AdminDtos.StatsDto;
import sa.natbokh.api.web.dto.AdminDtos.StepLine;
import sa.natbokh.api.web.dto.Dtos.DishDto;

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
public class AdminService {

    private final DishRepository dishes;
    private final IngredientRepository ingredients;

    @PersistenceContext
    private EntityManager em;

    public AdminService(DishRepository dishes, IngredientRepository ingredients) {
        this.dishes = dishes;
        this.ingredients = ingredients;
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
    }

    private static void apply(Ingredient i, IngredientRequest req) {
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
                i.getSortOrder(), i.getAliases().stream().sorted().toList(), usedInDishes, i.getCategory());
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
        if (dishes.existsById(req.id())) {
            throw new ConflictException("فيه أكلة بالكود \"" + req.id() + "\" بالفعل");
        }
        Dish dish = new Dish(req.id());
        applyFields(dish, req);
        addLines(dish, req);
        // persist (not save/merge): the id is set by us, so Spring Data would
        // otherwise treat the new dish as an existing row.
        em.persist(dish);
        em.flush();
        return CatalogService.toDto(dish);
    }

    public DishDto updateDish(String id, DishRequest req) {
        if (!id.equals(req.id())) {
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

    public DishDto setActive(String id, boolean active) {
        Dish dish = findDish(id);
        dish.setActive(active);
        return CatalogService.toDto(dish);
    }

    public void deleteDish(String id) {
        dishes.delete(findDish(id));
    }

    private Dish findDish(String id) {
        return dishes.findById(id).orElseThrow(() -> new NotFoundException("Dish not found: " + id));
    }

    private static void applyFields(Dish dish, DishRequest req) {
        dish.setName(req.name().trim());
        dish.setSubtitle(blankToNull(req.subtitle()));
        dish.setMinutes(req.minutes());
        dish.setLevel(req.level().trim());
        dish.setBaseServings(req.baseServings());
        dish.setCardColor(req.cardColor().toUpperCase());
        dish.setBaseColor(req.baseColor().toUpperCase());
        dish.setToppingColor(req.toppingColor().toUpperCase());
        dish.setCardImage(blankToNull(req.cardImage()));
        dish.setHeroImage(blankToNull(req.heroImage()));
        dish.setActive(req.active());
        dish.replaceMoods(req.moods() == null ? Set.of() : req.moods());
        dish.replaceMeals(req.meals());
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
