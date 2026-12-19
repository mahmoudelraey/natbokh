package sa.natbokh.api.ai.controller;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.ai.dto.AiDtos.FeedbackRequest;
import sa.natbokh.api.ai.dto.AiDtos.FeedbackResult;
import sa.natbokh.api.ai.dto.AiDtos.NamedJobRequest;
import sa.natbokh.api.ai.dto.AiJobRequest;
import sa.natbokh.api.ai.model.AiJob;
import sa.natbokh.api.ai.service.AiDishService;
import sa.natbokh.api.ai.service.AiQuotaService;
import sa.natbokh.api.ai.service.AiSuggestionService;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionRequest;

import java.util.List;
import java.util.Map;

/**
 * "اقتراحات ذكية". Public, like the other app endpoints.
 *
 * Flow used by the app:
 *   POST /api/v1/ai/jobs            → {id, done:false, pending:2, results:[]}
 *   GET  /api/v1/ai/jobs/{id}       → poll every ~1 s; results grow as each provider answers
 */
@RestController
@RequestMapping("/api/v1/ai")
public class AiController {

    private final AiSuggestionService ai;
    private final AiDishService dishes;
    private final AiQuotaService quota;

    public AiController(AiSuggestionService ai, AiDishService dishes, AiQuotaService quota) {
        this.ai = ai;
        this.dishes = dishes;
        this.quota = quota;
    }

    /** {"available": true} — which services/models we use stays private (see /api/v1/admin/ai/status). */
    @GetMapping("/status")
    public Map<String, Object> status() {
        return ai.publicStatus();
    }

    /**
     * Sends the request to every provider that still has free quota, in parallel.
     * Body: {"ingredients": ["فراخ","رز","طماطم"], "mood": "FAMILY", "meal": "LUNCH",
     *        "exclude": ["كشري"], "combo": false}
     *   exclude = dishes already shown ("اقتراحات أكتر"); combo = full meals ("اقترح منيو كامل")
     * Header X-Device-Id: the phone's id, for its daily AI limit (429 when used up).
     */
    @PostMapping("/jobs")
    @ResponseStatus(HttpStatus.ACCEPTED)
    public AiSuggestionService.PublicJob start(@Valid @RequestBody AiJobRequest request,
                                               @RequestParam(defaultValue = "false") boolean fresh,
                                               @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
                                               HttpServletRequest http) {
        AiJob job = ai.start(request.toSuggestionRequest(), fresh, request.excludeOrEmpty(),
                quota.gate(deviceId, http.getRemoteAddr()), request.isCombo());
        return ai.publicJob(job.id());
    }

    /**
     * A recipe for a dish the user searched for and didn't find: {"name": "كشك", "meal": "LUNCH"}.
     * Ours or a saved one when we have it, else one AI service writes it (one of the phone's
     * daily AI requests). Same answer as POST /jobs; poll GET /jobs/{id}.
     */
    @PostMapping("/named-jobs")
    @ResponseStatus(HttpStatus.ACCEPTED)
    public AiSuggestionService.PublicJob startNamed(@Valid @RequestBody NamedJobRequest request,
                                                    @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
                                                    HttpServletRequest http) {
        AiJob job = ai.startNamed(request.name(), request.meal(), quota.gate(deviceId, http.getRemoteAddr()));
        return ai.publicJob(job.id());
    }

    /** {id, done, pending, results: [{source: "ai"|"saved"|"trusted", suggestion}], error, remaining, limitReached} */
    @GetMapping("/jobs/{id}")
    public AiSuggestionService.PublicJob job(@PathVariable String id) {
        return ai.publicJob(id);
    }

    /** One-shot version: waits for every provider, then returns all dishes. */
    @PostMapping("/suggestions")
    public List<SuggestionDto> suggest(@Valid @RequestBody SuggestionRequest request) {
        return ai.suggest(request);
    }

    /**
     * Sent when the user leaves the cook screen of an AI dish.
     * Body: {"deviceId": "…", "completed": true, "seconds": 1260, "liked": true}
     * Enough real completions with 👍 make the dish TRUSTED (it joins the catalog).
     */
    @PostMapping("/dishes/{id}/feedback")
    public FeedbackResult feedback(@PathVariable String id, @Valid @RequestBody FeedbackRequest request) {
        return dishes.feedback(id, request);
    }
}
