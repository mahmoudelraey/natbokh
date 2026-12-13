package sa.natbokh.api.share.controller;

import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishIngredientDto;
import sa.natbokh.api.catalog.service.DishLookup;
import sa.natbokh.api.common.exception.NotFoundException;
import sa.natbokh.api.rating.dto.RatingDtos.Ratings;
import sa.natbokh.api.rating.service.RatingService;
import sa.natbokh.api.settings.service.SettingsService;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.Map;

/**
 * Shared dish links: https://&lt;domain&gt;/d/{id}.
 * <ul>
 *   <li>Phones with the app: Android opens the recipe in the app directly (App Links,
 *       needs /.well-known/assetlinks.json with the signing key's SHA-256 from the admin).</li>
 *   <li>Everyone else: a small page with the photo, time and ingredients, and buttons to
 *       open it in the app or get the app. WhatsApp/Facebook show it as a card (og: tags).</li>
 * </ul>
 */
@RestController
public class ShareController {

    static final String PACKAGE = "sa.natbokh.natbokh_eh";
    static final String STORE = "https://play.google.com/store/apps/details?id=" + PACKAGE;

    private final DishLookup dishes;
    private final RatingService ratings;
    private final SettingsService settings;

    public ShareController(DishLookup dishes, RatingService ratings, SettingsService settings) {
        this.dishes = dishes;
        this.ratings = ratings;
        this.settings = settings;
    }

    /** The recipe for a shared link opened in the app (catalog or a kept AI dish). */
    @GetMapping("/api/v1/shared/dishes/{id}")
    public DishDto sharedDish(@PathVariable String id) {
        return dishes.find(id).orElseThrow(() -> new NotFoundException("الأكلة مش موجودة"));
    }

    @GetMapping(value = "/.well-known/assetlinks.json", produces = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<List<Map<String, Object>>> assetLinks() {
        List<String> prints = settings.current().androidCertSha256();
        List<Map<String, Object>> body = prints.isEmpty() ? List.of() : List.of(Map.of(
                "relation", List.of("delegate_permission/common.handle_all_urls"),
                "target", Map.of(
                        "namespace", "android_app",
                        "package_name", PACKAGE,
                        "sha256_cert_fingerprints", prints)));
        return ResponseEntity.ok().cacheControl(CacheControl.maxAge(Duration.ofHours(1))).body(body);
    }

    @GetMapping(value = "/d/{id}", produces = MediaType.TEXT_HTML_VALUE + ";charset=UTF-8")
    public ResponseEntity<String> page(@PathVariable String id) {
        String base = ServletUriComponentsBuilder.fromCurrentContextPath().build().toUriString();
        DishDto dish = dishes.find(id).orElse(null);
        if (dish == null) {
            return ResponseEntity.status(404).contentType(MediaType.TEXT_HTML)
                    .body(html(base, "الوصفة مش موجودة · نطبخ إيه النهارده؟",
                            "يمكن اتشالت. نزّل التطبيق واكتشف أكلات تانية.", base + "/share.jpg",
                            base + "/d/" + enc(id),
                            "<h1>الوصفة دي مش موجودة</h1><p class=\"sub\">يمكن اتشالت. جرّب التطبيق واكتشف أكلات تانية.</p>"
                                    + "<a class=\"btn\" href=\"" + STORE + "\">نزّل التطبيق</a>"));
        }
        String url = base + "/d/" + enc(dish.id());
        String image = imageUrl(base, dish.heroImage() != null ? dish.heroImage() : dish.cardImage());
        Ratings ratings = this.ratings.ratings(dish.id());
        String stars = ratings.count() > 0
                ? "⭐ " + ratings.average() + " (" + ratings.count() + " تقييم)" : null;
        String description = dish.minutes() + " دقيقة · " + dish.ingredients().size() + " مكونات"
                + (stars == null ? "" : " · " + stars)
                + (dish.subtitle() == null || dish.subtitle().isBlank() ? "" : " · " + dish.subtitle());

        StringBuilder body = new StringBuilder();
        body.append("<img class=\"hero\" src=\"").append(esc(image)).append("\" alt=\"\">");
        body.append("<h1>").append(esc(dish.name())).append("</h1>");
        body.append("<p class=\"sub\">").append(esc(description)).append("</p>");
        // intent:// opens the app when it's installed, else Google Play (Android Chrome).
        String intent = "intent://" + url.replaceFirst("^https?://", "") + "#Intent;scheme=https;package="
                + PACKAGE + ";S.browser_fallback_url=" + enc(STORE) + ";end";
        body.append("<a class=\"btn\" href=\"").append(esc(intent)).append("\">افتح الوصفة في التطبيق</a>");
        body.append("<a class=\"btn ghost\" href=\"").append(STORE).append("\">نزّل نطبخ إيه النهارده؟</a>");
        body.append("<h2>المكونات</h2><ul>");
        for (DishIngredientDto i : dish.ingredients()) {
            body.append("<li>").append(esc(i.name())).append("</li>");
        }
        body.append("</ul><p class=\"foot\">الخطوات بالتفصيل والمؤقت والصوت في التطبيق 👨‍🍳</p>");

        return ResponseEntity.ok()
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(10)).cachePublic())
                .body(html(base, dish.name() + " · نطبخ إيه النهارده؟", description, image, url, body.toString()));
    }

    private static String html(String base, String title, String description, String image, String url, String body) {
        return """
                <!doctype html>
                <html lang="ar" dir="rtl">
                <head>
                <meta charset="utf-8">
                <meta name="viewport" content="width=device-width, initial-scale=1">
                <title>%1$s</title>
                <meta name="description" content="%2$s">
                <meta property="og:type" content="website">
                <meta property="og:site_name" content="نطبخ إيه النهارده؟">
                <meta property="og:title" content="%1$s">
                <meta property="og:description" content="%2$s">
                <meta property="og:image" content="%3$s">
                <meta property="og:url" content="%4$s">
                <meta property="og:locale" content="ar_EG">
                <meta name="twitter:card" content="summary_large_image">
                <link rel="icon" href="%5$s/favicon.ico">
                <style>
                  body{margin:0;background:#111522;color:#F4F5F8;font-family:system-ui,"Segoe UI",Tahoma,sans-serif}
                  main{max-width:520px;margin:0 auto;padding:0 18px 32px}
                  .hero{width:100%%;aspect-ratio:16/10;object-fit:cover;border-radius:0 0 26px 26px;display:block;background:#1B2232}
                  h1{font-size:28px;margin:20px 0 6px}
                  h2{font-size:19px;margin:26px 0 8px}
                  .sub{color:#A7ADBC;margin:0 0 18px;line-height:1.6}
                  .btn{display:block;text-align:center;background:#D8F36B;color:#111522;font-weight:800;
                       text-decoration:none;padding:16px;border-radius:18px;margin:10px 0;font-size:17px}
                  .btn.ghost{background:#1B2232;color:#F4F5F8;border:1px solid #30394B}
                  ul{background:#1B2232;border:1px solid #30394B;border-radius:20px;padding:12px 34px 12px 18px;line-height:2}
                  .foot{color:#788397;text-align:center;margin-top:22px}
                </style>
                </head>
                <body><main>%6$s</main></body>
                </html>
                """.formatted(esc(title), esc(description), esc(image), esc(url), esc(base), body);
    }

    /** Uploaded photos are on this server; built-in app pictures aren't, so they get the default one. */
    private static String imageUrl(String base, String image) {
        if (image != null && image.startsWith("/api/")) {
            return base + image;
        }
        if (image != null && image.startsWith("https://")) {
            return image;
        }
        return base + "/share.jpg";
    }

    private static String enc(String s) {
        return URLEncoder.encode(s, StandardCharsets.UTF_8);
    }

    static String esc(String s) {
        if (s == null) {
            return "";
        }
        StringBuilder b = new StringBuilder(s.length());
        for (char c : s.toCharArray()) {
            switch (c) {
                case '<' -> b.append("&lt;");
                case '>' -> b.append("&gt;");
                case '&' -> b.append("&amp;");
                case '"' -> b.append("&quot;");
                case '\'' -> b.append("&#39;");
                default -> b.append(c);
            }
        }
        return b.toString();
    }
}
