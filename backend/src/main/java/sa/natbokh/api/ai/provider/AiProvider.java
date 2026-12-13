package sa.natbokh.api.ai.provider;

import sa.natbokh.api.ai.exception.AiRateLimitedException;
import sa.natbokh.api.ai.exception.AiUnavailableException;

import java.util.Map;

/**
 * One place that can write recipes: a hosted free tier (Groq, Gemini, OpenRouter…)
 * or a local Ollama model. All of them get the same prompt and JSON schema.
 */
public interface AiProvider {

    /** Short id used in config and in the API, e.g. "groq". */
    String id();

    /** Name shown to users, e.g. "Groq". */
    String label();

    String model();

    /** False when the provider can't be used at all (for example: no API key). */
    boolean isConfigured();

    /** Cheap health check used by /api/v1/ai/status. */
    boolean isReachable();

    /**
     * One chat turn that must answer with JSON matching {@code schema}.
     *
     * @return the JSON text
     * @throws AiRateLimitedException when the free quota is used up
     * @throws AiUnavailableException for any other failure
     */
    String chatJson(String system, String user, Map<String, Object> schema, double temperature, int maxTokens);

    /** Removes a leading <think>…</think> block and ```json fences if a model still sends them. */
    static String cleanJson(String text) {
        String t = text == null ? "" : text.strip();
        int end = t.indexOf("</think>");
        if (t.startsWith("<think>") && end >= 0) {
            t = t.substring(end + "</think>".length()).strip();
        }
        if (t.startsWith("```")) {
            int firstLine = t.indexOf('\n');
            int lastFence = t.lastIndexOf("```");
            if (firstLine > 0 && lastFence > firstLine) {
                t = t.substring(firstLine + 1, lastFence).strip();
            }
        }
        return t;
    }
}
