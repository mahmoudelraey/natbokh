package sa.natbokh.api.web;

import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.service.SuggestionService;
import sa.natbokh.api.web.dto.Dtos.SuggestionDto;
import sa.natbokh.api.web.dto.Dtos.SuggestionRequest;

import java.util.List;

@RestController
@RequestMapping("/api/v1")
public class SuggestionController {

    private final SuggestionService suggestions;

    public SuggestionController(SuggestionService suggestions) {
        this.suggestions = suggestions;
    }

    /**
     * Example body:
     * {"ingredients": ["فراخ","رز","بصل","طماطم"], "mood": "FAMILY", "meal": "LUNCH"}
     */
    @PostMapping("/suggestions")
    public List<SuggestionDto> suggest(@Valid @RequestBody SuggestionRequest request) {
        return suggestions.suggest(request);
    }
}
