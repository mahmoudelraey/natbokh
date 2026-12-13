package sa.natbokh.api.tts.service;

import org.junit.jupiter.api.Test;
import sa.natbokh.api.catalog.dto.CatalogDtos.CookStepDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;

import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class SpeechTextTest {

    @Test
    void cleansRecipeText() {
        assertEquals("ضيف نص كوب رز، و٢ معلقة كبيرة زيت", SpeechText.clean("ضيف ½ كوب رز - و٢ م.ك زيت"));
        assertEquals("سخّن الفرن على 180 درجة، حرارة متوسطة", SpeechText.clean("سخّن الفرن على 180° (حرارة متوسطة) 🔥"));
        assertEquals("200 جرام لحمة أو فراخ", SpeechText.clean("200 جم لحمة / فراخ"));
        assertEquals("حط الجبنة", SpeechText.clean("حط الجبنة"));
    }

    @Test
    void egyptianDurations() {
        assertEquals("حوالي دقيقة", SpeechText.duration(60));
        assertEquals("حوالي دقيقتين", SpeechText.duration(120));
        assertEquals("حوالي ٥ دقايق", SpeechText.duration(300));
        assertEquals("حوالي ١٥ دقيقة", SpeechText.duration(900));
        assertEquals("", SpeechText.duration(0));
    }

    @Test
    void stepSentence() {
        DishDto dish = new DishDto("koshari", "كشري", "", 60, "سهلة", 4, Set.of(), Set.of(), "#fff", "#fff", "#fff",
                null, null, List.of(new DishIngredientDto("عدس", 1, "كوب")),
                List.of(new CookStepDto("اسلق العدس", 600, List.of()), new CookStepDto("قدّم", 0, List.of())), true);
        assertEquals("الخطوة ١ من ٢. اسلق العدس. المدة حوالي ١٠ دقايق.", SpeechText.step(dish, 0));
        assertEquals("الخطوة ٢ من ٢. قدّم.", SpeechText.step(dish, 1));
    }

    @Test
    void ssmlIsEscaped() {
        String ssml = SpeechText.ssml("a<b & 'c'", "ar-EG-SalmaNeural", "-8%");
        assertTrue(ssml.contains("a&lt;b &amp; &apos;c&apos;"));
        assertTrue(ssml.contains("<voice name='ar-EG-SalmaNeural'>"));
    }
}
