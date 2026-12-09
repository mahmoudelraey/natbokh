package sa.natbokh.api.web;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import sa.natbokh.api.images.ImageStorage;
import sa.natbokh.api.service.AdminService;
import sa.natbokh.api.web.dto.AdminDtos.ActiveRequest;
import sa.natbokh.api.web.dto.AdminDtos.AdminIngredientDto;
import sa.natbokh.api.web.dto.AdminDtos.CategoryImageRequest;
import sa.natbokh.api.web.dto.AdminDtos.DishRequest;
import sa.natbokh.api.web.dto.AdminDtos.ImageUploadDto;
import sa.natbokh.api.web.dto.AdminDtos.IngredientRequest;
import sa.natbokh.api.web.dto.AdminDtos.MeDto;
import sa.natbokh.api.web.dto.AdminDtos.StatsDto;
import sa.natbokh.api.web.dto.Dtos.CategoryDto;
import sa.natbokh.api.web.dto.Dtos.DishDto;

import java.util.List;

/** Admin web app API. Protected by SecurityConfig (role ADMIN). */
@RestController
@RequestMapping("/api/v1/admin")
public class AdminController {

    private final AdminService admin;
    private final ImageStorage images;

    public AdminController(AdminService admin, ImageStorage images) {
        this.admin = admin;
        this.images = images;
    }

    // ---- Images ----

    /**
     * Uploads a photo (JPG/PNG/WebP, up to 5 MB) into the images folder and returns its address.
     * The admin then saves that address with the dish, ingredient or category; a replaced photo
     * is deleted from the folder at that point. {@code kind}: dish, ingredient or category.
     */
    @PostMapping(path = "/images", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public ImageUploadDto uploadImage(@RequestParam String kind, @RequestPart("file") MultipartFile file) {
        return new ImageUploadDto(images.save(kind, file));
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

    /** Used by the admin app's login screen to check the credentials. */
    @GetMapping("/me")
    public MeDto me(Authentication auth) {
        return new MeDto(auth.getName());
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
