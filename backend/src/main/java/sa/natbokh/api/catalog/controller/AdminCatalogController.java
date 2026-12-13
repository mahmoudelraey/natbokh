package sa.natbokh.api.catalog.controller;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.ActiveRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.AdminIngredientDto;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.CategoryImageRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.DishRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.IngredientRequest;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.StatsDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.CategoryDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.AdminCatalogService;
import sa.natbokh.api.common.config.SecurityConfig;

import java.util.List;

/** Admin web app API. Protected by SecurityConfig (role ADMIN). */
@RestController
@RequestMapping("/api/v1/admin")
public class AdminCatalogController {

    private final AdminCatalogService admin;

    public AdminCatalogController(AdminCatalogService admin) {
        this.admin = admin;
    }

    // ---- Category pictures (أقسام المكونات) ----

    @GetMapping("/categories")
    public List<CategoryDto> categories() {
        return admin.listCategories();
    }

    @PutMapping("/categories/{code}")
    public CategoryDto setCategoryImage(@PathVariable String code, @Valid @RequestBody CategoryImageRequest req) {
        return admin.setCategoryImage(code, req);
    }

    @GetMapping("/stats")
    public StatsDto stats() {
        return admin.stats();
    }

    // ---- Ingredients ----

    @GetMapping("/ingredients")
    public List<AdminIngredientDto> ingredients() {
        return admin.listIngredients();
    }

    @PostMapping("/ingredients")
    @ResponseStatus(HttpStatus.CREATED)
    public AdminIngredientDto createIngredient(@Valid @RequestBody IngredientRequest req) {
        return admin.createIngredient(req);
    }

    @PutMapping("/ingredients/{id}")
    public AdminIngredientDto updateIngredient(@PathVariable Long id, @Valid @RequestBody IngredientRequest req) {
        return admin.updateIngredient(id, req);
    }

    @DeleteMapping("/ingredients/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteIngredient(@PathVariable Long id) {
        admin.deleteIngredient(id);
    }

    // ---- Dishes ----

    @GetMapping("/dishes")
    public List<DishDto> dishes() {
        return admin.listDishes();
    }

    @GetMapping("/dishes/{id}")
    public DishDto dish(@PathVariable String id) {
        return admin.getDish(id);
    }

    @PostMapping("/dishes")
    @ResponseStatus(HttpStatus.CREATED)
    public DishDto createDish(@Valid @RequestBody DishRequest req) {
        return admin.createDish(req);
    }

    @PutMapping("/dishes/{id}")
    public DishDto updateDish(@PathVariable String id, @Valid @RequestBody DishRequest req) {
        return admin.updateDish(id, req);
    }

    /** Show/hide a dish in the mobile app without deleting it. */
    @PatchMapping("/dishes/{id}/active")
    public DishDto setActive(@PathVariable String id, @RequestBody ActiveRequest req) {
        return admin.setActive(id, req.active());
    }

    @DeleteMapping("/dishes/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteDish(@PathVariable String id) {
        admin.deleteDish(id);
    }
}
