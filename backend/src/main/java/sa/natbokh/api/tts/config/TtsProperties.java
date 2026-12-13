package sa.natbokh.api.tts.config;

/**
 * The Egyptian voice that reads cooking steps. Stored in the database and edited in the admin
 * (الإعدادات), except {@code cacheDir} (app.tts.cache-dir: a folder on the server).
 * Off until a key and region are set; the app then uses the phone's own voice.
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
public record TtsProperties(
        String key,
        String region,
        String voice,
        String rate,
        long monthlyCharLimit,
        String cacheDir,
        int timeoutSeconds) {

    @Override
    public String toString() {
        // Never log the key.
        return "TtsProperties[" + voice + " in " + region + ", key " + (isConfigured() ? "set" : "not set") + "]";
    }

    public boolean isConfigured() {
        return key != null && !key.isBlank() && region != null && !region.isBlank();
    }
}
