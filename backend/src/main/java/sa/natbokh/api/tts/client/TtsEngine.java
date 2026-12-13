package sa.natbokh.api.tts.client;

/** Text in, mp3 bytes out. */
public interface TtsEngine {
    byte[] synthesize(String text);
}
