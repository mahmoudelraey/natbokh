package sa.natbokh.api.user.service;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.stereotype.Component;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.common.exception.UnauthorizedException;
import sa.natbokh.api.settings.service.SettingsService;

import java.time.Instant;
import java.util.List;
import java.util.Set;

/**
 * Checks the ID token the app gets from "Sign in with Google": signed by Google (keys from
 * Google's public list, cached by the decoder), not expired, made for our app
 * (admin setting auth.google-client-ids) and with a verified email.
 */
@Component
public class GoogleTokens {

    private static final String KEYS = "https://www.googleapis.com/oauth2/v3/certs";
    private static final Set<String> ISSUERS = Set.of("accounts.google.com", "https://accounts.google.com");

    /** What we keep from a Google account. */
    public record GoogleUser(String sub, String email, String name, String photoUrl) {
    }

    private final SettingsService settings;
    private final JwtDecoder decoder;

    @Autowired
    public GoogleTokens(SettingsService settings) {
        this(settings, NimbusJwtDecoder.withJwkSetUri(KEYS).build());
    }

    GoogleTokens(SettingsService settings, JwtDecoder decoder) {
        this.settings = settings;
        this.decoder = decoder; // checks the signature and exp/nbf
    }

    public GoogleUser verify(String idToken) {
        List<String> clientIds = settings.current().googleClientIds();
        if (clientIds.isEmpty()) {
            throw new BadRequestException("الدخول بجوجل مش متاح دلوقتي");
        }
        if (idToken == null || idToken.isBlank() || idToken.length() > 4096) {
            throw new UnauthorizedException("جوجل مرجّعش بيانات الدخول، جرّب تاني");
        }
        Jwt jwt;
        try {
            jwt = decoder.decode(idToken);
        } catch (JwtException e) {
            throw new UnauthorizedException("مقدرناش نتأكد من حساب جوجل، جرّب تاني");
        }
        String issuer = jwt.getClaimAsString("iss");
        List<String> audience = jwt.getAudience();
        Instant expires = jwt.getExpiresAt();
        boolean verified = Boolean.parseBoolean(String.valueOf(jwt.getClaims().get("email_verified")));
        if (issuer == null || !ISSUERS.contains(issuer)
                || audience == null || audience.stream().noneMatch(clientIds::contains)
                || expires == null || expires.isBefore(Instant.now())
                || jwt.getSubject() == null || jwt.getSubject().length() > 64
                || !verified) {
            throw new UnauthorizedException("مقدرناش نتأكد من حساب جوجل، جرّب تاني");
        }
        return new GoogleUser(jwt.getSubject(),
                cut(jwt.getClaimAsString("email"), 254),
                cut(jwt.getClaimAsString("name"), 60),
                cut(jwt.getClaimAsString("picture"), 500));
    }

    private static String cut(String s, int max) {
        if (s == null || s.isBlank()) {
            return null;
        }
        s = s.strip();
        return s.length() > max ? s.substring(0, max) : s;
    }
}
