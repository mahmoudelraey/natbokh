package sa.natbokh.api.tts.service;

import sa.natbokh.api.catalog.dto.CatalogDtos.CookStepDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Turns recipe text into something that sounds natural when read aloud.
 * The mobile app has the same rules (lib/utils/speech_text.dart) for the phone's own voice.
 */
public final class SpeechText {

    /** Fixed sentences the app can ask for. */
    public enum Phrase {
        TIME_UP("الوقت خلص"),
        DONE("بالهنا والشفا، الأكلة جاهزة");

        public final String text;

        Phrase(String text) {
            this.text = text;
        }
    }

    // Order matters: longer forms first.
    private static final Map<String, String> REPLACE = new LinkedHashMap<>();

    static {
        REPLACE.put("1/2", "نص");
        REPLACE.put("1/4", "ربع");
        REPLACE.put("3/4", "تلت أرباع");
        REPLACE.put("1/3", "تلت");
        REPLACE.put("½", "نص");
        REPLACE.put("¼", "ربع");
        REPLACE.put("¾", "تلت أرباع");
        REPLACE.put("⅓", "تلت");
        REPLACE.put("⅔", "تلتين");
        REPLACE.put("م.ك", "معلقة كبيرة");
        REPLACE.put("م ك", "معلقة كبيرة");
        REPLACE.put("م.ص", "معلقة صغيرة");
        REPLACE.put("م ص", "معلقة صغيرة");
        REPLACE.put("كجم", "كيلو");
        REPLACE.put("°", " درجة");
        REPLACE.put("&", " و ");
        REPLACE.put("+", " و ");
    }

    private static final Pattern UNIT_GRAM = Pattern.compile("(?<=[\\d٠-٩]\\s?)(جم|ج)(?![\\p{IsArabic}])");
    private static final Pattern UNIT_ML = Pattern.compile("(?<=[\\d٠-٩]\\s?)مل(?![\\p{IsArabic}])");
    private static final Pattern DASHES = Pattern.compile("\\s*[–—-]\\s*");
    private static final Pattern SLASH = Pattern.compile("\\s*/\\s*");
    private static final Pattern BRACKETS = Pattern.compile("[()\\[\\]{}«»\"]");
    private static final Pattern SYMBOLS = Pattern.compile("[*#_~|<>•►✓✔️]|[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}]");
    private static final Pattern SPACES = Pattern.compile("\\s+");
    private static final Pattern COMMA_RUNS = Pattern.compile("(\\s*،\\s*)+");

    private SpeechText() {
    }

    /** Cleans a sentence: fractions, unit abbreviations, symbols and dashes become words or pauses. */
    public static String clean(String raw) {
        if (raw == null) {
            return "";
        }
        String s = raw;
        for (Map.Entry<String, String> e : REPLACE.entrySet()) {
            s = s.replace(e.getKey(), e.getValue());
        }
        s = UNIT_GRAM.matcher(s).replaceAll("جرام");
        s = UNIT_ML.matcher(s).replaceAll("ملّي");
        s = BRACKETS.matcher(s).replaceAll("، ");
        s = SYMBOLS.matcher(s).replaceAll(" ");
        s = DASHES.matcher(s).replaceAll("، ");
        s = SLASH.matcher(s).replaceAll(" أو ");
        s = COMMA_RUNS.matcher(s).replaceAll("، ");
        s = SPACES.matcher(s).replaceAll(" ").trim();
        while (s.startsWith("،")) {
            s = s.substring(1).trim();
        }
        while (s.endsWith("،")) {
            s = s.substring(0, s.length() - 1).trim();
        }
        return s;
    }

    /** "الخطوة ٢ من ٥. … المدة حوالي ١٠ دقايق." */
    public static String step(DishDto dish, int index) {
        List<CookStepDto> steps = dish.steps();
        CookStepDto step = steps.get(index);
        StringBuilder sb = new StringBuilder();
        sb.append("الخطوة ").append(arNum(index + 1)).append(" من ").append(arNum(steps.size())).append(". ");
        String text = clean(step.text());
        sb.append(text);
        if (!text.endsWith(".") && !text.endsWith("؟") && !text.endsWith("!")) {
            sb.append('.');
        }
        String time = duration(step.seconds());
        if (!time.isEmpty()) {
            sb.append(" المدة ").append(time).append('.');
        }
        return sb.toString();
    }

    /** Egyptian way of saying a duration: دقيقة، دقيقتين، ٣ دقايق، ١٥ دقيقة. */
    static String duration(int seconds) {
        if (seconds <= 0) {
            return "";
        }
        if (seconds < 60) {
            return counted(seconds, "ثانية", "ثانيتين", "ثواني", "ثانية");
        }
        int minutes = Math.round(seconds / 60f);
        return "حوالي " + counted(minutes, "دقيقة", "دقيقتين", "دقايق", "دقيقة");
    }

    private static String counted(int n, String one, String two, String few, String many) {
        if (n == 1) {
            return one;
        }
        if (n == 2) {
            return two;
        }
        return arNum(n) + " " + (n <= 10 ? few : many);
    }

    static String arNum(int n) {
        String digits = "٠١٢٣٤٥٦٧٨٩";
        StringBuilder sb = new StringBuilder();
        for (char c : Integer.toString(n).toCharArray()) {
            sb.append(Character.isDigit(c) ? digits.charAt(c - '0') : c);
        }
        return sb.toString();
    }

    /** SSML for Azure, with the text escaped. */
    public static String ssml(String text, String voice, String rate) {
        String lang = voice.length() >= 5 ? voice.substring(0, 5) : "ar-EG";
        return "<speak version='1.0' xml:lang='" + lang + "'>"
                + "<voice name='" + escape(voice) + "'>"
                + "<prosody rate='" + escape(rate) + "'>" + escape(text) + "</prosody>"
                + "</voice></speak>";
    }

    private static String escape(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
                .replace("\"", "&quot;").replace("'", "&apos;");
    }
}
