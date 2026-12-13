package sa.natbokh.api.catalog.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import sa.natbokh.api.catalog.model.Ingredient;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface IngredientRepository extends JpaRepository<Ingredient, Long> {

    List<Ingredient> findAllByOrderBySortOrderAsc();

    Optional<Ingredient> findByName(String name);

    List<Ingredient> findByNameIn(Collection<String> names);

    /** Rows of [ingredientId, number of dishes using it]. */
    @Query("select di.ingredient.id, count(distinct di.dish.id) from DishIngredient di group by di.ingredient.id")
    List<Object[]> countDishesPerIngredient();

    @Query("select count(di) from DishIngredient di where di.ingredient.id = :id")
    long countRecipeLines(@Param("id") Long id);

    @Query("select count(s) from CookStep s join s.uses u where u.id = :id")
    long countStepUses(@Param("id") Long id);
}
