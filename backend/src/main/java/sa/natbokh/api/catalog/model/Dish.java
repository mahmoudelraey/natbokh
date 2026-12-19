package sa.natbokh.api.catalog.model;

import jakarta.persistence.CascadeType;
import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.OneToMany;
import jakarta.persistence.OrderBy;
import jakarta.persistence.Table;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

@Entity
@Table(name = "dish")
public class Dish {

    /** Slug, e.g. "kabsa". Never changes after creation. */
    @Id
    private String id;

    @Column(nullable = false)
    private String name;

    private String subtitle;

    private int minutes;

    @Column(nullable = false)
    private String level;

    @Column(name = "base_servings")
    private int baseServings;

    @Column(name = "card_color")
    private String cardColor;

    @Column(name = "base_color")
    private String baseColor;

    @Column(name = "topping_color")
    private String toppingColor;

    @Column(name = "card_image")
    private String cardImage;

    @Column(name = "hero_image")
    private String heroImage;

    private boolean active = true;

    @ElementCollection(targetClass = Mood.class)
    @CollectionTable(name = "dish_mood", joinColumns = @JoinColumn(name = "dish_id"))
    @Column(name = "mood")
    @Enumerated(EnumType.STRING)
    private Set<Mood> moods = new HashSet<>();

    @ElementCollection(targetClass = Meal.class)
    @CollectionTable(name = "dish_meal", joinColumns = @JoinColumn(name = "dish_id"))
    @Column(name = "meal")
    @Enumerated(EnumType.STRING)
    private Set<Meal> meals = new HashSet<>();

    /** Other names people use for it (طعمية: فلافل), for search and for matching AI dishes. */
    @ElementCollection
    @CollectionTable(name = "dish_alias", joinColumns = @JoinColumn(name = "dish_id"))
    @Column(name = "alias")
    private Set<String> aliases = new java.util.LinkedHashSet<>();

    @OneToMany(mappedBy = "dish", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("sortOrder")
    private List<DishIngredient> ingredients = new ArrayList<>();

    @OneToMany(mappedBy = "dish", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("sortOrder")
    private List<CookStep> steps = new ArrayList<>();

    protected Dish() {
        // for JPA
    }

    public Dish(String id) {
        this.id = id;
    }

    public String getId() { return id; }
    public String getName() { return name; }
    public String getSubtitle() { return subtitle; }
    public int getMinutes() { return minutes; }
    public String getLevel() { return level; }
    public int getBaseServings() { return baseServings; }
    public String getCardColor() { return cardColor; }
    public String getBaseColor() { return baseColor; }
    public String getToppingColor() { return toppingColor; }
    public String getCardImage() { return cardImage; }
    public String getHeroImage() { return heroImage; }
    public boolean isActive() { return active; }
    public Set<Mood> getMoods() { return moods; }
    public Set<Meal> getMeals() { return meals; }
    public List<DishIngredient> getIngredients() { return ingredients; }
    public List<CookStep> getSteps() { return steps; }

    public void setName(String name) { this.name = name; }
    public void setSubtitle(String subtitle) { this.subtitle = subtitle; }
    public void setMinutes(int minutes) { this.minutes = minutes; }
    public void setLevel(String level) { this.level = level; }
    public void setBaseServings(int baseServings) { this.baseServings = baseServings; }
    public void setCardColor(String cardColor) { this.cardColor = cardColor; }
    public void setBaseColor(String baseColor) { this.baseColor = baseColor; }
    public void setToppingColor(String toppingColor) { this.toppingColor = toppingColor; }
    public void setCardImage(String cardImage) { this.cardImage = cardImage; }
    public void setHeroImage(String heroImage) { this.heroImage = heroImage; }
    public void setActive(boolean active) { this.active = active; }

    public Set<String> getAliases() { return aliases; }

    public void replaceAliases(Collection<String> newAliases) {
        aliases.clear();
        aliases.addAll(newAliases);
    }

    public void replaceMoods(Collection<Mood> newMoods) {
        moods.clear();
        moods.addAll(newMoods);
    }

    public void replaceMeals(Collection<Meal> newMeals) {
        meals.clear();
        meals.addAll(newMeals);
    }

    public void addIngredient(Ingredient ingredient, BigDecimal qty, String unit) {
        ingredients.add(new DishIngredient(this, ingredient, qty, unit, ingredients.size() + 1));
    }

    public void addStep(String instruction, int seconds, List<Ingredient> uses) {
        steps.add(new CookStep(this, steps.size() + 1, instruction, seconds, uses));
    }
}
