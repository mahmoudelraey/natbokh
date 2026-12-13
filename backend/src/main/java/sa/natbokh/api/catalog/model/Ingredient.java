package sa.natbokh.api.catalog.model;

import jakarta.persistence.CollectionTable;
import jakarta.persistence.Column;
import jakarta.persistence.ElementCollection;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.Table;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.Set;

@Entity
@Table(name = "ingredient")
public class Ingredient {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 60)
    private String name;

    private String emoji;

    /** Uploaded photo (/api/v1/images/…); the app shows the emoji when there is none. */
    private String image;

    /** In every kitchen (oil, salt, water): never reported as missing. */
    private boolean staple;

    /** Shown as a chip in the app. */
    private boolean selectable;

    @Column(name = "sort_order")
    private int sortOrder;

    /** Group on the app's Home screen: VEGETABLES, PROTEIN, DAIRY, STARCHES, LEGUMES, SPICES (null for staples). */
    @Column(length = 20)
    private String category;

    @ElementCollection
    @CollectionTable(name = "ingredient_alias", joinColumns = @JoinColumn(name = "ingredient_id"))
    @Column(name = "alias")
    private Set<String> aliases = new LinkedHashSet<>();

    protected Ingredient() {
        // for JPA
    }

    public Ingredient(String name) {
        this.name = name;
    }

    public Long getId() { return id; }
    public String getName() { return name; }
    public String getEmoji() { return emoji; }
    public String getImage() { return image; }
    public boolean isStaple() { return staple; }
    public boolean isSelectable() { return selectable; }
    public int getSortOrder() { return sortOrder; }
    public String getCategory() { return category; }
    public Set<String> getAliases() { return aliases; }

    public void setName(String name) { this.name = name; }
    public void setEmoji(String emoji) { this.emoji = emoji; }
    public void setImage(String image) { this.image = image; }
    public void setStaple(boolean staple) { this.staple = staple; }
    public void setSelectable(boolean selectable) { this.selectable = selectable; }
    public void setSortOrder(int sortOrder) { this.sortOrder = sortOrder; }
    public void setCategory(String category) { this.category = category; }

    public void replaceAliases(Collection<String> newAliases) {
        aliases.clear();
        aliases.addAll(newAliases);
    }
}
