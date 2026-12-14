package sa.natbokh.api.settings.model;

import sa.natbokh.api.common.exception.BadRequestException;

import java.time.ZoneId;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.regex.Pattern;

/**
 * Every general setting the admin can edit (AI services have their own table).
 * The admin page is built from this list, so a new setting needs a line here, a row in a
 * Flyway migration (see V10__seed_settings.sql) and a field in {@link AppSettings}.
 */
public enum SettingDef {

    // ---- الذكاء الاصطناعي ----
    AI_SUGGESTIONS_COUNT("ai.suggestions-count", Group.AI, Type.INT,
            "عدد الأكلات من كل خدمة", "كام أكلة نطلب من كل خدمة ذكاء اصطناعي في الطلب الواحد", 1, 10, "5"),
    AI_MAX_TOKENS("ai.max-tokens", Group.AI, Type.INT,
            "أقصى طول للإجابة (tokens)", "للخدمات اللي مالهاش قيمة خاصة بيها", 200, 16000, "1400"),
    AI_CACHE_MINUTES("ai.cache-minutes", Group.AI, Type.INT,
            "حفظ نفس الإجابة (دقايق)", "نفس المكونات والوجبة والمزاج بترجع نفس الإجابة طول المدة دي من غير طلب جديد", 0, 1440, "60"),
    AI_CUISINE("ai.cuisine", Group.AI, Type.CHOICE,
            "المطبخ", "الأكلات اللي الذكاء الاصطناعي بيقترح منها", 0, 0, "EGYPTIAN", "EGYPTIAN"),

    // ---- حدود الاستخدام ----
    QUOTA_DEVICE("quota.device-daily-limit", Group.QUOTA, Type.INT,
            "طلبات لكل موبايل في اليوم", "الإجابات المحفوظة مش بتتحسب. صفر = الذكاء الاصطناعي واقف للكل", 0, 1000, "10"),
    QUOTA_IP("quota.ip-daily-limit", Group.QUOTA, Type.INT,
            "طلبات لكل عنوان شبكة في اليوم", "حماية لو حد غيّر رقم الجهاز", 0, 10000, "40"),
    QUOTA_ZONE("quota.zone", Group.QUOTA, Type.ZONE,
            "اليوم بيبدأ حسب توقيت", "مثلاً Africa/Cairo أو Asia/Riyadh", 0, 0, "Africa/Cairo"),

    // ---- اعتماد أكلات الذكاء الاصطناعي ----
    TRUST_COMPLETIONS("trust.completions-to-trust", Group.TRUST, Type.INT,
            "عدد الأجهزة اللي طبختها للآخر عشان تتعتمد", "وبعدد 👍 مش أقل من 👎", 1, 1000, "1"),
    TRUST_DISLIKES("trust.dislikes-to-reject", Group.TRUST, Type.INT,
            "عدد 👎 اللي يرفض الأكلة", "لو 👎 أكتر من 👍", 1, 1000, "3"),
    TRUST_MIN_SECONDS("trust.min-seconds", Group.TRUST, Type.INT,
            "أقل وقت طبخ يتحسب (ثواني)", null, 0, 7200, "60"),
    TRUST_MIN_FRACTION("trust.min-time-fraction", Group.TRUST, Type.DECIMAL,
            "أقل نسبة من وقت الخطوات", "من ٠ لـ ١، مثلاً 0.5 = نص وقت المؤقتات", 0, 1, "0.5"),

    // ---- الصوت ----
    TTS_KEY("tts.key", Group.TTS, Type.SECRET,
            "مفتاح Azure Speech", "فاضي = الموبايل يقرأ بصوته", 0, 0, null),
    TTS_REGION("tts.region", Group.TTS, Type.TEXT,
            "منطقة Azure", "مثلاً westeurope", 0, 0, ""),
    TTS_VOICE("tts.voice", Group.TTS, Type.TEXT,
            "الصوت", "ar-EG-SalmaNeural (ست) أو ar-EG-ShakirNeural (راجل)", 0, 0, "ar-EG-SalmaNeural"),
    TTS_RATE("tts.rate", Group.TTS, Type.TEXT,
            "سرعة الكلام", "مثلاً -8% (أبطأ شوية) أو 0%", 0, 0, "-8%"),
    TTS_MONTHLY_CHARS("tts.monthly-char-limit", Group.TTS, Type.INT,
            "حد الحروف في الشهر", "المجاني ٥٠٠,٠٠٠، سيب هامش", 0, 50_000_000, "450000"),
    TTS_TIMEOUT("tts.timeout-seconds", Group.TTS, Type.INT,
            "مهلة الطلب (ثواني)", null, 1, 120, "15"),

    // ---- دخول لوحة التحكم ----
    ADMIN_USERNAME("admin.username", Group.ADMIN, Type.TEXT,
            "اسم المستخدم", null, 0, 0, "admin"),
    ADMIN_PASSWORD("admin.password", Group.ADMIN, Type.PASSWORD,
            "كلمة السر", "اكتب كلمة سر جديدة (٨ حروف على الأقل) أو سيبها فاضية", 0, 0, null),

    // ---- تسجيل الدخول ----
    AUTH_GOOGLE_CLIENT_IDS("auth.google-client-ids", Group.AUTH, Type.TEXT,
            "Google Web client ID",
            "من Google Cloud → Credentials (النوع Web application). لو أكتر من واحد افصلهم بفاصلة. فاضي = الدخول بجوجل واقف",
            0, 0, ""),

    // ---- مشاركة الأكلات ----
    SHARE_ANDROID_SHA256("share.android-cert-sha256", Group.SHARE, Type.TEXT,
            "بصمة SHA-256 لمفتاح توقيع التطبيق",
            "من Play Console → App integrity → App signing. عشان اللينكات المتشاركة تفتح التطبيق على طول. لو أكتر من واحدة افصلهم بفاصلة",
            0, 0, ""),

    // ---- صور أكلات الذكاء الاصطناعي ----
    PIXABAY_KEY("photos.pixabay-key", Group.PHOTOS, Type.SECRET,
            "مفتاح Pixabay API",
            "مجاني: اعمل حساب على pixabay.com وهتلاقي المفتاح في pixabay.com/api/docs. بندوّر بيه على صورة لكل أكلة من الذكاء الاصطناعي. فاضي = من غير صور",
            0, 0, null),

    // ---- الويب ----
    CORS_ORIGINS("cors.allowed-origin-patterns", Group.WEB, Type.LIST,
            "مواقع مسموح لها تكلّم الـ API من المتصفح", "مفصولة بفاصلة، مثلاً http://localhost:*", 0, 0, "http://localhost:*,http://127.0.0.1:*");

    public enum Group {
        AI("الذكاء الاصطناعي"),
        QUOTA("حدود الاستخدام اليومية"),
        TRUST("اعتماد أكلات الذكاء الاصطناعي"),
        TTS("الصوت (قراءة الخطوات)"),
        ADMIN("دخول لوحة التحكم"),
        AUTH("تسجيل الدخول في التطبيق"),
        SHARE("مشاركة الأكلات"),
        PHOTOS("صور أكلات الذكاء الاصطناعي"),
        WEB("الويب");

        public final String label;

        Group(String label) {
            this.label = label;
        }
    }

    /** SECRET is stored encrypted and never sent back; PASSWORD is stored as a hash. */
    public enum Type { INT, DECIMAL, TEXT, CHOICE, LIST, ZONE, SECRET, PASSWORD }

    private static final Pattern RATE = Pattern.compile("[+-]?\\d{1,2}%");
    private static final Pattern SHA256 = Pattern.compile("([0-9A-F]{2}:){31}[0-9A-F]{2}");
    private static final Pattern REGION = Pattern.compile("[a-z0-9]{0,40}");

    public final String key;
    public final Group group;
    public final Type type;
    public final String label;
    public final String help;
    public final double min;
    public final double max;
    public final List<String> choices;
    /** Used when the database has no value (the real defaults are seeded by Flyway V10). */
    public final String defaultValue;

    SettingDef(String key, Group group, Type type, String label, String help, double min, double max,
               String defaultValue, String... choices) {
        this.key = key;
        this.group = group;
        this.type = type;
        this.label = label;
        this.help = help;
        this.min = min;
        this.max = max;
        this.choices = List.of(choices);
        this.defaultValue = defaultValue;
    }

    public boolean isSecret() {
        return type == Type.SECRET || type == Type.PASSWORD;
    }

    public static Optional<SettingDef> byKey(String key) {
        return Arrays.stream(values()).filter(d -> d.key.equals(key)).findFirst();
    }

    /** The value as it will be stored (trimmed), or throws with an Arabic message for the admin. */
    public String validate(String raw) {
        String v = raw == null ? "" : raw.strip();
        switch (type) {
            case INT -> {
                long n;
                try {
                    n = Long.parseLong(v);
                } catch (NumberFormatException e) {
                    throw invalid("لازم رقم صحيح");
                }
                if (n < min || n > max) {
                    throw invalid("لازم بين " + (long) min + " و " + (long) max);
                }
                return Long.toString(n);
            }
            case DECIMAL -> {
                double n;
                try {
                    n = Double.parseDouble(v);
                } catch (NumberFormatException e) {
                    throw invalid("لازم رقم");
                }
                if (Double.isNaN(n) || n < min || n > max) {
                    throw invalid("لازم بين " + min + " و " + max);
                }
                return Double.toString(n);
            }
            case CHOICE -> {
                if (!choices.contains(v)) {
                    throw invalid("اختار من: " + String.join("، ", choices));
                }
                return v;
            }
            case ZONE -> {
                try {
                    ZoneId.of(v);
                } catch (RuntimeException e) {
                    throw invalid("توقيت مش معروف، مثلاً Africa/Cairo");
                }
                return v;
            }
            case LIST -> {
                List<String> items = Arrays.stream(v.split(",")).map(String::strip).filter(s -> !s.isEmpty()).toList();
                if (items.isEmpty()) {
                    throw invalid("لازم قيمة واحدة على الأقل");
                }
                return String.join(",", items);
            }
            case PASSWORD -> {
                if (v.length() < 8) {
                    throw invalid("كلمة السر لازم ٨ حروف على الأقل");
                }
                return v;
            }
            case SECRET -> {
                return v;
            }
            default -> {
                if (v.length() > 500) {
                    throw invalid("طويل قوي");
                }
                if (this == ADMIN_USERNAME && (v.length() < 3 || v.contains(" "))) {
                    throw invalid("٣ حروف على الأقل ومن غير مسافات");
                }
                if (this == TTS_RATE && !RATE.matcher(v).matches()) {
                    throw invalid("مثلاً -8% أو 0% أو +10%");
                }
                if (this == TTS_REGION && !REGION.matcher(v).matches()) {
                    throw invalid("حروف إنجليزي صغيرة وأرقام بس، مثلاً westeurope");
                }
                if (this == AUTH_GOOGLE_CLIENT_IDS) {
                    List<String> ids = splitList(v);
                    if (ids.stream().anyMatch(id -> !id.endsWith(".apps.googleusercontent.com") || id.contains(" "))) {
                        throw invalid("كل ID لازم يخلص بـ .apps.googleusercontent.com");
                    }
                    return String.join(",", ids);
                }
                if (this == SHARE_ANDROID_SHA256) {
                    List<String> prints = splitList(v.toUpperCase());
                    if (prints.stream().anyMatch(f -> !SHA256.matcher(f).matches())) {
                        throw invalid("كل بصمة شكلها كده AB:CD:… (٣٢ جزء)");
                    }
                    return String.join(",", prints);
                }
                if (this == TTS_VOICE && v.isEmpty()) {
                    throw invalid("لازم اسم صوت");
                }
                return v;
            }
        }
    }

    /** "a, b,,c" -> [a, b, c]. */
    public static List<String> splitList(String v) {
        return v == null ? List.of()
                : Arrays.stream(v.split(",")).map(String::strip).filter(s -> !s.isEmpty()).toList();
    }

    private BadRequestException invalid(String why) {
        return new BadRequestException(label + ": " + why);
    }
}
