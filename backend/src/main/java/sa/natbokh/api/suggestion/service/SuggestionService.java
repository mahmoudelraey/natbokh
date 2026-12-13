package sa.natbokh.api.suggestion.service;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.IngredientDto;
import sa.natbokh.api.catalog.service.CatalogService;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionRequest;

import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
public class SuggestionService {

    static final int MAX_MISSING = 2;

    private final CatalogService catalog;

    public SuggestionService(CatalogService catalog) {
        this.catalog = catalog;
    }

    public List<SuggestionDto> suggest(SuggestionRequest request) {
        List<DishDto> dishes = catalog.listDishes();
        Map<String, DishDto> byId = dishes.stream()
                .collect(Collectors.toMap(DishDto::id, Function.identity()));

        List<SuggestionRanker.Candidate> candidates = dishes.stream()
                .map(d -> new SuggestionRanker.Candidate(
                        d.id(),
                        d.ingredients().stream().map(DishIngredientDto::name).toList(),
                        d.moods(),
                        d.meals(),
                        d.minutes()))
                .toList();

        Set<String> spices = catalog.listIngredients().stream()
                .filter(i -> "SPICES".equals(i.category()))
                .map(IngredientDto::name)
                .collect(Collectors.toSet());

        return SuggestionRanker.rank(
                        candidates,
                        new HashSet<>(request.ingredients()),
                        catalog.stapleNames(),
                        spices,
                        request.mood(),
                        request.meal(),
                        MAX_MISSING,
                        1)
                .stream()
                .map(r -> new SuggestionDto(byId.get(r.id()), r.missing(), r.percent()))
                .toList();
    }
}
