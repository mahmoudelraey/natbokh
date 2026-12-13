package sa.natbokh.api.ai.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.ai.service.AiSuggestionService;
import sa.natbokh.api.common.config.SecurityConfig;

import java.util.Map;

/** Full AI status (providers, models, used today, paused…) — admin only (SecurityConfig). */
@RestController
public class AdminAiStatusController {

    private final AiSuggestionService ai;

    public AdminAiStatusController(AiSuggestionService ai) {
        this.ai = ai;
    }

    @GetMapping("/api/v1/admin/ai/status")
    public Map<String, Object> status() {
        return ai.status();
    }
}
