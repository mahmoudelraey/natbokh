package sa.natbokh.api.ai.provider;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import sa.natbokh.api.ai.config.AiProperties;
import sa.natbokh.api.ai.exception.AiRateLimitedException;
import sa.natbokh.api.ai.exception.AiUnavailableException;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Any API that speaks the OpenAI "chat completions" format:
 * Groq (https://api.groq.com/openai/v1), Gemini (https://generativelanguage.googleapis.com/v1beta/openai),
 * OpenRouter (https://openrouter.ai/api/v1), Cerebras (https://api.cerebras.ai/v1)…
 *
 * Asks for structured output (response_format json_schema). If a model doesn't support it,
 * retries once with plain JSON mode and the schema written into the prompt.
 */
public class OpenAiCompatibleProvider implements AiProvider {

    private static final Logger log = LoggerFactory.getLogger(OpenAiCompatibleProvider.class);

    /** Used when a 429 has no Retry-After header. */
    static final Duration DEFAULT_RETRY = Duration.ofMinutes(1);
    /** Used when the daily quota is gone: probe again every hour. */
    static final Duration DAILY_RETRY = Duration.ofHours(1);

    private final AiProperties.Provider cfg;
    private final ObjectMapper json;
    private final HttpClient http;
    private final String baseUrl;

    public OpenAiCompatibleProvider(AiProperties.Provider cfg, ObjectMapper json) {
        this.cfg = cfg;
        this.json = json;
        String url = cfg.baseUrl() == null ? "" : cfg.baseUrl().strip();
        this.baseUrl = url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
        this.http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(8)).build();
    }

    @Override
    public String id() {
        return cfg.id();
    }

    @Override
    public String label() {
        return cfg.label();
    }

    @Override
    public String model() {
        return cfg.model();
    }

    @Override
    public boolean isConfigured() {
        return cfg.enabled() && !baseUrl.isBlank() && cfg.model() != null && !cfg.model().isBlank()
                && cfg.apiKey() != null && !cfg.apiKey().isBlank();
    }

    @Override
    public boolean isReachable() {
        // Hosted APIs: don't spend quota on health checks. Configured = usable.
        return isConfigured();
    }

    @Override
    public String chatJson(String system, String user, Map<String, Object> schema, double temperature,
                           int maxTokens) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", cfg.model());
        body.put("temperature", temperature);
        body.put("max_tokens", maxTokens);
        body.put("messages", List.of(
                Map.of("role", "system", "content", system),
                Map.of("role", "user", "content", user)));
        body.put("response_format", Map.of(
                "type", "json_schema",
                "json_schema", Map.of("name", "recipes", "schema", schema, "strict", false)));
        body.putAll(cfg.extraBody());

        try {
            HttpResponse<String> response = post(body);

            if (response.statusCode() == 400 && mentionsResponseFormat(response.body())) {
                // Model without json_schema support: fall back to JSON mode + schema in the prompt.
                body.put("response_format", Map.of("type", "json_object"));
                body.put("messages", List.of(
                        Map.of("role", "system", "content",
                                system + "\nشكل الـ JSON المطلوب (JSON Schema):\n" + json.writeValueAsString(schema)),
                        Map.of("role", "user", "content", user)));
                response = post(body);
            }

            int status = response.statusCode();
            if (status == 429) {
                throw rateLimited(response);
            }
            if (status == 401 || status == 403) {
                log.warn("{}: API key rejected ({})", id(), status);
                throw new AiUnavailableException(label() + ": الـ API key غلط أو مش مفعّل");
            }
            if (status == 404) {
                throw new AiUnavailableException(label() + ": الموديل \"" + model() + "\" مش موجود");
            }
            if (status != 200) {
                log.warn("{} returned {}: {}", id(), status, abbreviate(response.body()));
                throw new AiUnavailableException(label() + " رجّع خطأ (" + status + ")");
            }

            JsonNode message = json.readTree(response.body()).path("choices").path(0).path("message");
            String text = AiProvider.cleanJson(message.path("content").asText(""));
            if (text.isBlank()) {
                throw new AiUnavailableException(label() + " مردّش بحاجة");
            }
            return text;
        } catch (IOException e) {
            log.warn("{} not reachable: {}", id(), e.toString());
            throw new AiUnavailableException(label() + " مش متاح دلوقتي");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AiUnavailableException("الطلب اتلغى");
        }
    }

    private HttpResponse<String> post(Map<String, Object> body) throws IOException, InterruptedException {
        HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl + "/chat/completions"))
                .timeout(Duration.ofSeconds(cfg.timeoutSeconds()))
                .header("Content-Type", "application/json")
                .header("Authorization", "Bearer " + cfg.apiKey().strip())
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body), StandardCharsets.UTF_8))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private AiRateLimitedException rateLimited(HttpResponse<String> response) {
        Duration wait = retryAfter(
                response.headers().firstValue("retry-after").orElse(null), response.body());
        log.info("{} rate limited, pausing for {}", id(), wait);
        return new AiRateLimitedException(label() + ": خلص الحد المجاني مؤقتًا", wait);
    }

    /** Retry-After header (seconds) if present; a long pause when the body says the *daily* quota is gone. */
    static Duration retryAfter(String header, String body) {
        String b = body == null ? "" : body.toLowerCase(Locale.ROOT);
        boolean daily = b.contains("per day") || b.contains("perday") || b.contains("daily")
                || b.contains("(rpd)") || b.contains("tokens per day");
        if (header != null) {
            try {
                long seconds = (long) Math.ceil(Double.parseDouble(header.strip()));
                if (seconds > 0) {
                    return Duration.ofSeconds(Math.min(seconds, Duration.ofHours(24).toSeconds()));
                }
            } catch (NumberFormatException ignored) {
                // HTTP-date form: fall through to the defaults
            }
        }
        return daily ? DAILY_RETRY : DEFAULT_RETRY;
    }

    static boolean mentionsResponseFormat(String body) {
        String b = body == null ? "" : body.toLowerCase(Locale.ROOT);
        return b.contains("response_format") || b.contains("json_schema") || b.contains("response format");
    }

    private static String abbreviate(String s) {
        return s == null || s.length() <= 400 ? s : s.substring(0, 400) + "…";
    }
}
