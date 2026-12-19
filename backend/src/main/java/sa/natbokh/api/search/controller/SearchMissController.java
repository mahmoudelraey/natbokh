package sa.natbokh.api.search.controller;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.search.service.SearchMissService;
import sa.natbokh.api.search.service.SearchMissService.SearchMiss;

import java.util.List;

/**
 * POST /api/v1/search-misses (the app, public): {"query": "كشك"} when a search found nothing.
 * GET/DELETE /api/v1/admin/search-misses (admin): the most searched ones.
 */
@RestController
public class SearchMissController {

    public record MissRequest(@NotBlank @Size(max = 60) String query) {
    }

    private final SearchMissService misses;

    public SearchMissController(SearchMissService misses) {
        this.misses = misses;
    }

    @PostMapping("/api/v1/search-misses")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void record(@Valid @RequestBody MissRequest request) {
        misses.record(request.query());
    }

    @GetMapping("/api/v1/admin/search-misses")
    public List<SearchMiss> top(@RequestParam(defaultValue = "100") int limit) {
        return misses.top(limit);
    }

    @DeleteMapping("/api/v1/admin/search-misses")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void dismiss(@RequestParam String key) {
        if (!misses.dismiss(key)) {
            throw new NotFoundException("Search not found: " + key);
        }
    }
}
