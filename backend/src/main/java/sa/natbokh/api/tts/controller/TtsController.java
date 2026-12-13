package sa.natbokh.api.tts.controller;

import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.tts.exception.TtsUnavailableException;
import sa.natbokh.api.tts.service.SpeechText;
import sa.natbokh.api.tts.service.TtsService;

import java.time.Duration;
import java.util.Locale;
import java.util.Map;

/**
 * Cook-mode voice. Only reads text that is already ours (dish steps, fixed phrases), never
 * free text from the client, so nobody can spend the quota on their own sentences.
 * 204 = no server voice right now: the app uses the phone's voice.
 */
@RestController
@RequestMapping("/api/v1/tts")
public class TtsController {

    private static final MediaType MP3 = MediaType.parseMediaType("audio/mpeg");

    private final TtsService tts;

    public TtsController(TtsService tts) {
        this.tts = tts;
    }

    @GetMapping("/status")
    public Map<String, Object> status() {
        return Map.of("available", tts.available());
    }

    @GetMapping("/dishes/{dishId}/steps/{index}")
    public ResponseEntity<byte[]> step(@PathVariable String dishId, @PathVariable int index) {
        try {
            return mp3(tts.step(dishId, index));
        } catch (TtsUnavailableException e) {
            return ResponseEntity.noContent().build();
        }
    }

    @GetMapping("/phrases/{name}")
    public ResponseEntity<byte[]> phrase(@PathVariable String name) {
        SpeechText.Phrase phrase;
        try {
            phrase = SpeechText.Phrase.valueOf(name.toUpperCase(Locale.ROOT).replace('-', '_'));
        } catch (IllegalArgumentException e) {
            return ResponseEntity.notFound().build();
        }
        try {
            return mp3(tts.phrase(phrase));
        } catch (TtsUnavailableException e) {
            return ResponseEntity.noContent().build();
        }
    }

    private static ResponseEntity<byte[]> mp3(byte[] body) {
        return ResponseEntity.ok()
                .contentType(MP3)
                // Same text = same audio; an edited step gets new text and so a new file.
                .cacheControl(CacheControl.maxAge(Duration.ofHours(6)).cachePublic())
                .body(body);
    }
}
