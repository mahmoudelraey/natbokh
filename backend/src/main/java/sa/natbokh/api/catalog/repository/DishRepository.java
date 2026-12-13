package sa.natbokh.api.catalog.repository;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import sa.natbokh.api.catalog.model.Dish;

import java.util.List;
import java.util.Optional;

public interface DishRepository extends JpaRepository<Dish, String> {

    List<Dish> findByActiveTrueOrderByName();

    Optional<Dish> findByIdAndActiveTrue(String id);

    /** Admin: active and hidden dishes. */
    List<Dish> findAllByOrderByName();

    long countByActiveTrue();

    /** Rows of [meal, count] for active dishes. */
    @Query("select m, count(d) from Dish d join d.meals m where d.active = true group by m")
    List<Object[]> countActiveByMeal();
}
