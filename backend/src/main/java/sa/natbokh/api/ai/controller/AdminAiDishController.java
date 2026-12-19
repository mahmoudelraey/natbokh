package sa.natbokh.api.ai.controller;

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
import sa.natbokh.api.ai.dto.AiDtos.AdminAiDishDto;
import sa.natbokh.api.ai.dto.AiDtos.AiDishStatusRequest;
import sa.natbokh.api.ai.model.AiDishStatus;
import sa.natbokh.api.ai.service.AiDishService;
import sa.natbokh.api.catalog.dto.AdminCatalogDtos.DishImagesRequest;
import sa.natbokh.api.common.config.SecurityConfig;

import java.util.List;

/** Review of saved AI dishes in the admin app. Protected by SecurityConfig (role ADMIN). */
@RestController
@RequestMapping("/api/v1/admin/ai-dishes")
public class AdminAiDishController {

    private final AiDishService dishes;

    private final sa.natbokh.api.catalog.service.AdminCatalogService catalog;

    public AdminAiDishController(AiDishService dishes, sa.natbokh.api.catalog.service.AdminCatalogService catalog) {
        this.catalog = catalog;
        this.dishes = dishes;
    }

    /** All saved AI dishes, or only one status (?status=PENDING). PENDING first, most cooked first. */
    @GetMapping
    public List<AdminAiDishDto> list(@RequestParam(required = false) AiDishStatus status) {
        return dishes.list(status);
    }

    /** TRUSTED / REJECTED / HIDDEN lock the status; PENDING gives control back to the automatic rules. */
    @PatchMapping("/{id}/status")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void setStatus(@PathVariable String id, @Valid @RequestBody AiDishStatusRequest request) {
        dishes.setStatus(id, request.status());
    }

    /** The dish's photos: addresses from POST /api/v1/admin/images (empty = none). */
    @PutMapping("/{id}/images")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void setImages(@PathVariable String id, @Valid @RequestBody DishImagesRequest request) {
        dishes.setImages(id, request.cardImage(), request.heroImage());
    }

    /** Our dishes that look most like this one, best first: choices for "دي نفس أكلة…". */
    @GetMapping("/{id}/similar")
    public List<sa.natbokh.api.catalog.dto.CatalogDtos.DishDto> similar(@PathVariable String id) {
        return dishes.similar(id, 8);
    }

    /**
     * "دي نفس أكلة…": the AI dish is one of ours. Its name becomes another name of our dish
     * (so the app answers with our recipe from now on) and the AI copy is hidden (kept with
     * its votes). Body: {"dishId": "dish-ab12cd34"}.
     */
    @PostMapping("/{id}/same-as")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void sameAs(@PathVariable String id, @Valid @RequestBody SameAsRequest request) {
        catalog.addAlias(request.dishId(), dishes.name(id));
        dishes.setStatus(id, AiDishStatus.HIDDEN);
    }

    public record SameAsRequest(@jakarta.validation.constraints.NotBlank String dishId) {
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable String id) {
        dishes.delete(id);
    }
}
