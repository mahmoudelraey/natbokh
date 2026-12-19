package sa.natbokh.api.ai.model;

import sa.natbokh.api.catalog.model.Meal;
import sa.natbokh.api.catalog.model.Mood;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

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
            "الكبسة، المندي، البيتزا، السوشي، الكاري الهندي",
            Map.of(
                    Meal.BREAKFAST, List.of(
                            "فول مدمس", "طعمية", "بيض بالبسطرمة", "شكشوكة", "عجة", "فول بالبيض",
                            "جبنة قريش بالطماطم", "بيض مسلوق", "بطاطس محمرة", "فطير مشلتت", "بليلة",
                            "عيش بلدي بالجبنة الرومي", "مش بالطماطم", "فول بالزيت الحار"),
                    Meal.LUNCH, List.of(
                            "ملوخية بالفراخ ورز", "محشي ورق عنب", "محشي كرنب", "محشي كوسة وباذنجان",
                            "بامية باللحمة", "فاصوليا خضرا باللحمة", "بسلة بالجزر", "فاصوليا بيضا",
                            "كشري", "فتة باللحمة", "مكرونة بالبشاميل", "رز معمر", "صينية بطاطس بالفراخ",
                            "كفتة داود باشا", "رز بالشعرية", "سمك بلطي مقلي",
                            "صيادية سمك", "فراخ بانيه", "كبدة إسكندراني", "حمام محشي", "تورلي",
                            "رقاق باللحمة", "طاجن عكاوي"),
                    Meal.DINNER, List.of(
                            "فول مدمس", "طعمية", "عجة", "بيض بالطماطم", "شكشوكة", "كبدة إسكندراني",
                            "سجق إسكندراني", "حواوشي", "مكرونة بالصلصة", "مسقعة", "جبنة بالطماطم",
                            "فطير مشلتت", "بطاطس بالبيض", "كشري"),
                    Meal.APPETIZER, List.of(
                            "شوربة عدس", "شوربة لسان عصفور", "شوربة خضار", "شوربة فراخ", "شوربة طماطم",
                            "سلطة خضرا", "سلطة طحينة", "بابا غنوج", "سلطة زبادي بالخيار", "سلطة بطاطس",
                            "كول سلو", "تومية", "مخلل مشكل", "باذنجان مخلل", "لمون معصفر", "سلطة بنجر",
                            "حمص بالطحينة", "بصارة", "قرنبيط مقلي", "بطاطس محمرة", "كبيبة", "سمبوسك"),
                    Meal.DESSERT, List.of(
                            "رز بلبن", "أم علي", "بسبوسة", "كنافة بالقشطة", "قطايف بالمكسرات", "مهلبية",
                            "بليلة", "لقمة القاضي", "بلح الشام", "بقلاوة", "كحك العيد", "غريبة",
                            "كيكة البرتقال", "كريم كراميل", "صوابع زينب", "كسكسي بالسكر", "عاشورا",
                            "فطير بالعسل", "سلطة فواكه")));

    /** Words too common to identify a dish on their own (بيض بالطماطم ≠ بيض مسلوق). */
    private static final Set<String> GENERIC_FIRST_WORDS = Set.of(
            "بيض", "رز", "صينيه", "شوربه", "سمك", "فراخ", "طاجن", "مكرونه", "بطاطس", "جبنه",
            "عيش", "سلطه", "فول", "ام", "كريم", "صوابع", "كسكسي", "فطير",
            "قرنبيط", "باذنجان");

    /** Country name used in the prompt. */
    public final String country;
    /** Adjective for dishes: "أكلات مصرية". */
    public final String adjective;
    /** Examples the model should stay close to. */
    final String examples;
    /** Examples of what is NOT this cuisine (helps small models stay on track). */
    final String notExamples;

    /** Well-known home dishes per meal: the model picks from these first. */
    final Map<Meal, List<String>> famous;

    Cuisine(String country, String adjective, String examples, String notExamples,
            Map<Meal, List<String>> famous) {
        this.country = country;
        this.adjective = adjective;
        this.examples = examples;
        this.notExamples = notExamples;
        this.famous = famous;
    }

    /** Famous dishes for a meal (all meals when null), without duplicates. */
    public List<String> famousFor(Meal meal) {
        Set<String> out = new LinkedHashSet<>();
        if (meal != null) {
            out.addAll(famous.getOrDefault(meal, List.of()));
        } else {
            famous.values().forEach(out::addAll);
        }
        return List.copyOf(out);
    }

    /**
     * Whether a suggested name is one of the famous dishes ("ملوخية بالفراخ" matches
     * "ملوخية بالفراخ ورز", "محشي كرنب باللحمة" matches "محشي كرنب"). Used to rank real,
     * well-known dishes above unusual ones.
     */
    boolean isFamous(String name) {
        return famousRank(name, null) < 2;
    }

    /**
     * 0 = a famous dish of this meal (فول for breakfast), 1 = famous but for another meal
     * (محشي for breakfast), 2 = not on the list. Lower comes first.
     */
    public int famousRank(String name, Meal meal) {
        String n = AiJob.normalize(name);
        if (n.isEmpty()) {
            return 2;
        }
        if (meal != null && matchesAny(n, famous.getOrDefault(meal, List.of()))) {
            return 0;
        }
        for (List<String> dishes : famous.values()) {
            if (matchesAny(n, dishes)) {
                return meal == null ? 0 : 1;
            }
        }
        return 2;
    }

    private static boolean matchesAny(String normalizedName, List<String> dishes) {
        for (String dish : dishes) {
            String d = AiJob.normalize(dish);
            if (normalizedName.contains(d) || d.startsWith(normalizedName)) {
                return true;
            }
            String first = AiJob.normalize(dish.split(" ")[0]);
            if (!GENERIC_FIRST_WORDS.contains(first) && normalizedName.startsWith(first)) {
                return true;
            }
        }
        return false;
    }

    /** What the chosen meal means in an Egyptian home (first lines of the prompt). */
    public String mealGuide(Meal meal) {
        if (meal == null) {
            return "";
        }
        return switch (meal) {
            case BREAKFAST -> "الوجبة: فطار (الصبح). اقترح أكلات فطار " + adjective
                    + " بس، زي الفول والطعمية والبيض والجبن والفطير. ممنوع الطبيخ زي المحشي والملوخية والمسقعة.";
            case LUNCH -> "الوجبة: غدا (الوجبة الرئيسية). اقترح طبيخ غدا " + adjective
                    + " بيتي: طبيخ بالرز، محاشي، ملوخية، خضار باللحمة أو الفراخ، سمك، مكرونة بالفرن."
                    + " كل أكلة لازم تكون طبق رئيسي: ممنوع شوربة أو سلطة أو بطاطس محمرة أو مخلل أو حلو لوحدهم."
                    + " المسقعة أكلة عشا مش غدا.";
            case DINNER -> "الوجبة: عشا (بالليل). اقترح أكلات عشا " + adjective
                    + " خفيفة وسهلة زي الفول والطعمية والبيض والكبدة والسجق والحواوشي والمسقعة. بلاش طبيخ تقيل."
                    + " كل أكلة لازم تكون طبق رئيسي: ممنوع شوربة أو سلطة أو بطاطس محمرة أو مخلل أو حلو لوحدهم.";
            case APPETIZER -> "المطلوب: مقبلات بس (شوربة، سلطات، مخللات، وحاجات صغيرة جنب الأكل). اقترح مقبلات "
                    + adjective + " زي شوربة العدس والسلطة الخضرا والطحينة والبابا غنوج والمخلل. "
                    + "ممنوع أطباق رئيسية وممنوع حلويات.";
            case DESSERT -> "المطلوب: حلو (حلويات) بس. اقترح حلويات " + adjective
                    + " بتتعمل في البيت زي الرز بلبن وأم علي والبسبوسة والمهلبية والكنافة. ممنوع أي أكل حادق أو طبيخ.";
        };
    }

    /** What the chosen mood asks for. */
    public static String moodGuide(Mood mood) {
        if (mood == null) {
            return "";
        }
        return switch (mood) {
            case FAST -> "المود: سريع. كل أكلة تخلص في ٣٠ دقيقة أو أقل من أول التحضير لحد ما تتاكل.";
            case LIGHT -> "المود: خفيف. أكلات مش تقيلة على المعدة، من غير قلي كتير ولا دسم.";
            case FAMILY -> "المود: للعيلة. أكلات تكفي ٤ أفراد أو أكتر وتتعمل في حلة أو صينية كبيرة.";
            case HEALTHY -> "المود: صحي. زيت قليل، مشوي أو مسلوق بدل المقلي، وخضار كتير.";
        };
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

    public String systemPrompt() {
        return """
                انت شيف بيتي شاطر من %1$s، بتساعد الناس يطبخوا من اللي عندهم في البيت.
                قواعد مهمة:
                - اقترح %2$s فقط.
                - كل أكلة لازم تكون من المطبخ ده. ممنوع أكلات من مطابخ تانية (زي %3$s) حتى لو المكونات تسمح.
                - أكلات حقيقية بيطبخها الناس في البيوت كل يوم، بالاسم اللي بيقولوه في البيت
                  (زي: ملوخية بالفراخ ورز، محشي ورق عنب، محشي كرنب، بامية باللحمة).
                - ممنوع تخترع اسم أكلة، أو تدمج أكلتين في أكلة واحدة، أو تكتب "على الطريقة الـ…" أو "بلمسة …".
                - "name": اسم الأكلة المعروف بس، زي ما الناس بتقوله (طعمية، مش "طعمية (فلافل) مصري"):
                  من غير أقواس، ومن غير اسم البلد، ومن غير اسمين لنفس الأكلة، ومن غير كلام زي "سهلة" أو "بيتي".
                - لو مش متأكد إن الأكلة معروفة في %1$s، متقترحهاش.
                - اكتب كل حاجة بالعامية البسيطة اللي في %1$s.
                - لما تستخدم مكون من اللي عند المستخدم، اكتب اسمه بالظبط زي ما هو مكتوب.
                - الكميات واقعية والوحدات بسيطة: حبة، كيلو، جرام، كوب، ملعقة، معلقة صغيرة، علبة.
                - كل خطوة جملة واحدة واضحة. "minutes" هو وقت المؤقت للخطوة (0 لو مفيش انتظار).
                - "english": اسم الأكلة المعروف بالإنجليزي (زي Koshari أو Stuffed grape leaves أو Molokhia with chicken).
                - رد بـ JSON فقط حسب الشكل المطلوب.
                """.formatted(country, examples, notExamples);
    }
}
