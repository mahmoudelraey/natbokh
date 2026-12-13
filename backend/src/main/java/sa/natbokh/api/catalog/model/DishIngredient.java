package sa.natbokh.api.catalog.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.math.BigDecimal;

/** One line of a recipe: "فراخ · 1 كيلو". */
@Entity
@Table(name = "dish_ingredient")
public class DishIngredient {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "dish_id")
    private Dish dish;

    @ManyToOne(optional = false)
    @JoinColumn(name = "ingredient_id")
    private Ingredient ingredient;

    @Column(nullable = false)
    private BigDecimal qty;

    @Column(nullable = false)
    private String unit;

    @Column(name = "sort_order")
    private int sortOrder;

    protected DishIngredient() {
        // for JPA
    }

    DishIngredient(Dish dish, Ingredient ingredient, BigDecimal qty, String unit, int sortOrder) {
        this.dish = dish;
        this.ingredient = ingredient;
        this.qty = qty;
        this.unit = unit;
        this.sortOrder = sortOrder;
    }

    public Long getId() { return id; }
    public Dish getDish() { return dish; }
    public Ingredient getIngredient() { return ingredient; }
    public BigDecimal getQty() { return qty; }
    public String getUnit() { return unit; }
    public int getSortOrder() { return sortOrder; }
}
