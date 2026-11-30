package sa.natbokh.api.ai;

import java.util.Locale;

/**
 * Which kitchen the AI cooks from (app.ai.cuisine / AI_CUISINE). Egyptian for now;
 * add a value here (with its prompt text) to support another country later.
 */
public enum Cuisine {

    EGYPTIAN(
            "مصر",
            "مصرية",
            "أكلات مصرية بيتي معروفة في البيوت المصرية، زي: الملوخية، المحشي، المسقعة، الكشري، "
                    + "الفتة، البامية، الطواجن، الفول والطعمية، المكرونة بالبشاميل، الرز المعمر، "
                    + "الكفتة، صينية البطاطس، العدس، شوربة لسان العصفور، البيض بالبسطرمة",
            "الكبسة، المندي، البيتزا، السوشي، الكاري الهندي");

    /** Country name used in the prompt. */
    final String country;
    /** Adjective for dishes: "أكلات مصرية". */
    final String adjective;
    /** Examples the model should stay close to. */
    final String examples;
    /** Examples of what is NOT this cuisine (helps small models stay on track). */
    final String notExamples;

    Cuisine(String country, String adjective, String examples, String notExamples) {
        this.country = country;
        this.adjective = adjective;
        this.examples = examples;
        this.notExamples = notExamples;
    }

    /** Unknown or empty values fall back to EGYPTIAN. */
    public static Cuisine of(String value) {
        if (value == null || value.isBlank()) {
            return EGYPTIAN;
        }
        try {
            return valueOf(value.strip().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            return EGYPTIAN;
        }
    }

    String systemPrompt() {
        return """
                انت شيف بيتي شاطر من %1$s، بتساعد الناس يطبخوا من اللي عندهم في البيت.
                قواعد مهمة:
                - اقترح %2$s فقط.
                - كل أكلة لازم تكون من المطبخ ده. ممنوع أكلات من مطابخ تانية (زي %3$s) حتى لو المكونات تسمح.
                - أكلات حقيقية ومعروفة بأسمائها المعتادة في %1$s. متخترعش أكلات غريبة.
                - اكتب كل حاجة بالعامية البسيطة اللي في %1$s.
                - لما تستخدم مكون من اللي عند المستخدم، اكتب اسمه بالظبط زي ما هو مكتوب.
                - الكميات واقعية والوحدات بسيطة: حبة، كيلو، جرام، كوب، ملعقة، معلقة صغيرة، علبة.
                - كل خطوة جملة واحدة واضحة. "minutes" هو وقت المؤقت للخطوة (0 لو مفيش انتظار).
                - رد بـ JSON فقط حسب الشكل المطلوب.
                """.formatted(country, examples, notExamples);
    }
}
