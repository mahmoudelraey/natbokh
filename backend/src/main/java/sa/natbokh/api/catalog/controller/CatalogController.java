package sa.natbokh.api.catalog.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.catalog.dto.CatalogDtos.CategoryDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.IngredientDto;
import sa.natbokh.api.catalog.model.Ingredient;
import sa.natbokh.api.catalog.service.CatalogService;

import java.util.List;

@RestController
@RequestMapping("/api/v1")
public class CatalogController {

    private final CatalogService catalog;

    public CatalogController(CatalogService catalog) {
        this.catalog = catalog;
    }

    /** All ingredients: chips (selectable) and staples, with spoken aliases. */
    @GetMapping("/ingredients")
    public List<IngredientDto> ingredients() {
        return catalog.listIngredients();
    }

    /** Full recipe catalog. Small enough for the app to download once and rank offline. */
    @GetMapping("/dishes")
    public List<DishDto> dishes() {
        return catalog.listDishes();
    }

    /** Ingredient groups on Home with their uploaded pictures (null = the app's own picture). */
    @GetMapping("/categories")
    public List<CategoryDto> categories() {
        return catalog.listCategories();
    }

    @GetMapping("/dishes/{id}")
    public DishDto dish(@PathVariable String id) {
        return catalog.getDish(id);
    }
}
