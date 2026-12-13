package sa.natbokh.api.tts.client;

import sa.natbokh.api.tts.config.TtsProperties;
import sa.natbokh.api.tts.exception.TtsUnavailableException;
import sa.natbokh.api.tts.service.SpeechText;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

/** Azure Speech text-to-speech over REST: SSML in, mp3 out. */
public class AzureTtsClient implements TtsEngine {

    static final String OUTPUT_FORMAT = "audio-24khz-48kbitrate-mono-mp3";

    private final TtsProperties props;
    private final String endpoint;
    private final HttpClient http;

    public AzureTtsClient(TtsProperties props) {
        this(props, "https://" + props.region() + ".tts.speech.microsoft.com/cognitiveservices/v1");
    }

    AzureTtsClient(TtsProperties props, String endpoint) {
        this.props = props;
        this.endpoint = endpoint;
        this.http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(props.timeoutSeconds())).build();
    }

    @Override
    public byte[] synthesize(String text) {
        HttpRequest request = HttpRequest.newBuilder(URI.create(endpoint))
                .timeout(Duration.ofSeconds(props.timeoutSeconds()))
                .header("Ocp-Apim-Subscription-Key", props.key())
                .header("Content-Type", "application/ssml+xml; charset=utf-8")
                .header("X-Microsoft-OutputFormat", OUTPUT_FORMAT)
                .header("User-Agent", "natbokh-api")
                .POST(HttpRequest.BodyPublishers.ofString(
                        SpeechText.ssml(text, props.voice(), props.rate()), StandardCharsets.UTF_8))
                .build();
        HttpResponse<byte[]> response;
        try {
            response = http.send(request, HttpResponse.BodyHandlers.ofByteArray());
        } catch (IOException e) {
            throw new TtsUnavailableException("Azure TTS not reachable: " + e.getMessage());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new TtsUnavailableException("interrupted");
        }
        int status = response.statusCode();
        if (status == 200 && response.body().length > 0) {
            return response.body();
        }
        // 401/403: bad key or region; 429: free quota or rate limit.
        throw new TtsUnavailableException("Azure TTS answered " + status);
    }
}
