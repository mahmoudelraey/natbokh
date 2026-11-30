package sa.natbokh.api.tts;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Everything under {@code app.tts}: the Egyptian voice that reads cooking steps.
 * Off until {@code AZURE_SPEECH_KEY} is set; the app then uses the phone's own voice.
 *
 * @param key               Azure Speech resource key (Free F0 tier is enough)
 * @param region            Azure region of that resource, e.g. "westeurope"
 * @param voice             e.g. ar-EG-SalmaNeural (female) or ar-EG-ShakirNeural (male)
 * @param rate              speaking speed for SSML prosody, e.g. "-8%" (a bit slower)
 * @param monthlyCharLimit  stop calling Azure after this many characters a month
 *                          (Free F0 = 500,000; keep a safety margin)
 * @param cacheDir          where generated mp3 files are kept (one per text, reused by everyone)
 * @param timeoutSeconds    Azure request timeout
 */
@ConfigurationProperties("app.tts")
public record TtsProperties(
        String key,
        String region,
        @DefaultValue("ar-EG-SalmaNeural") String voice,
        @DefaultValue("-8%") String rate,
        @DefaultValue("450000") long monthlyCharLimit,
        @DefaultValue("./data/tts") String cacheDir,
        @DefaultValue("15") int timeoutSeconds) {

    public boolean isConfigured() {
        return key != null && !key.isBlank() && region != null && !region.isBlank();
    }
}
