package sa.natbokh.api.ai.provider;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import sa.natbokh.api.ai.config.AiProperties;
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
import java.util.Map;

/**
 * A local Ollama server (free, runs on your machine) as one AI provider.
 *
 * Uses Ollama's structured outputs: we send the JSON schema in "format".
 * Docs: https://github.com/ollama/ollama/blob/main/docs/api.md
 */
public class OllamaClient implements AiProvider {

    private static final Logger log = LoggerFactory.getLogger(OllamaClient.class);

    private final AiProperties.Provider cfg;
    private final ObjectMapper json;
    private final HttpClient http;
    private final String baseUrl;

    public OllamaClient(AiProperties.Provider cfg, ObjectMapper json) {
        this.cfg = cfg;
        this.json = json;
        String url = cfg.baseUrl() == null ? "http://localhost:11434" : cfg.baseUrl().strip();
        this.baseUrl = url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
        // HTTP/1.1: Ollama doesn't speak h2c, and the upgrade attempt can stall requests.
        this.http = HttpClient.newBuilder()
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(5))
                .build();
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
        return cfg.enabled() && cfg.model() != null && !cfg.model().isBlank();
    }

    @Override
    public String chatJson(String system, String user, Map<String, Object> schema, double temperature,
                           int maxTokens) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("model", model());
        body.put("stream", false);
        body.put("keep_alive", "15m");
        body.put("format", schema);
        // num_predict caps the answer length so a slow CPU can't run for ever.
        body.put("options", Map.of("temperature", temperature, "num_ctx", 4096, "num_predict", maxTokens));
        body.put("messages", List.of(
                Map.of("role", "system", "content", system),
                Map.of("role", "user", "content", user)));
        // Thinking models (qwen3…) are much slower with thinking on. Older models
        // reject the flag, in which case we retry without it.
        body.put("think", false);

        try {
            HttpResponse<String> response = post("/api/chat", body);
            if (response.statusCode() == 400 && response.body().contains("think")) {
                body.remove("think");
                response = post("/api/chat", body);
            }

            if (response.statusCode() == 404) {
                throw new AiUnavailableException(
                        "الموديل \"" + model() + "\" مش متنزل. شغّل: ollama pull " + model());
            }
            if (response.statusCode() != 200) {
                log.warn("Ollama returned {}: {}", response.statusCode(), response.body());
                throw new AiUnavailableException("Ollama رجّع خطأ (" + response.statusCode() + ")");
            }
            JsonNode content = json.readTree(response.body()).path("message").path("content");
            String text = AiProvider.cleanJson(content.asText(""));
            if (text.isBlank()) {
                throw new AiUnavailableException("Ollama مردّش بحاجة");
            }
            return text;
        } catch (IOException e) {
            log.warn("Ollama not reachable at {}: {}", baseUrl, e.toString());
            throw new AiUnavailableException("Ollama مش شغال دلوقتي");
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AiUnavailableException("الطلب اتلغى");
        }
    }

    private HttpResponse<String> post(String path, Map<String, Object> body)
            throws IOException, InterruptedException {
        HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl + path))
                .timeout(Duration.ofSeconds(cfg.timeoutSeconds()))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body), StandardCharsets.UTF_8))
                .build();
        return http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    /** True when Ollama answers and the configured model is downloaded. */
    @Override
    public boolean isReachable() {
        if (!isConfigured()) {
            return false;
        }
        try {
            HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl + "/api/tags"))
                    .timeout(Duration.ofSeconds(3))
                    .GET()
                    .build();
            HttpResponse<String> response =
                    http.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if (response.statusCode() != 200) {
                return false;
            }
            String wanted = model().contains(":") ? model() : model() + ":latest";
            for (JsonNode m : json.readTree(response.body()).path("models")) {
                String name = m.path("name").asText();
                if (name.equals(model()) || name.equals(wanted)) {
                    return true;
                }
            }
            return false;
        } catch (IOException e) {
            return false;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        }
    }
}
