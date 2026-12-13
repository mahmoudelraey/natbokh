package sa.natbokh.api.catalog.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.JoinTable;
import jakarta.persistence.ManyToMany;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OrderBy;
import jakarta.persistence.Table;

import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "cook_step")
public class CookStep {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "dish_id")
    private Dish dish;

    @Column(name = "sort_order")
    private int sortOrder;

    @Column(nullable = false, length = 500)
    private String instruction;

    /** Timer for this step (0 = no timer). */
    private int seconds;

    /** Ingredients used in this step (chips in cook mode). */
    @ManyToMany
    @JoinTable(
            name = "cook_step_ingredient",
            joinColumns = @JoinColumn(name = "step_id"),
            inverseJoinColumns = @JoinColumn(name = "ingredient_id"))
    @OrderBy("sortOrder")
    private List<Ingredient> uses = new ArrayList<>();

    protected CookStep() {
        // for JPA
    }

    CookStep(Dish dish, int sortOrder, String instruction, int seconds, List<Ingredient> uses) {
        this.dish = dish;
        this.sortOrder = sortOrder;
        this.instruction = instruction;
        this.seconds = seconds;
        this.uses = new ArrayList<>(uses);
    }

    public Long getId() { return id; }
    public Dish getDish() { return dish; }
    public int getSortOrder() { return sortOrder; }
    public String getInstruction() { return instruction; }
    public int getSeconds() { return seconds; }
    public List<Ingredient> getUses() { return uses; }
}
