package sa.natbokh.api.common.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import sa.natbokh.api.settings.service.SettingsService;

import java.util.List;

/**
 * CORS for browser clients during development: the Flutter web build and the
 * Angular admin. Mobile apps don't need CORS; they call the API directly.
 * Spring Security picks this bean up via {@code http.cors(...)}.
 */
@Configuration
public class WebConfig {

    /** Read from the settings on every request, so the admin can change the allowed sites at once. */
    @Bean
    public CorsConfigurationSource corsConfigurationSource(SettingsService settings) {
        return request -> {
            String path = request.getRequestURI().substring(request.getContextPath().length());
            if (!path.startsWith("/api/")) {
                return null;
            }
            return build(settings.current().corsOrigins());
        };
    }

    private record Built(List<String> origins, CorsConfiguration config) {
    }

    private volatile Built built;

    private CorsConfiguration build(List<String> allowedOriginPatterns) {
        Built cached = built;
        if (cached != null && cached.origins().equals(allowedOriginPatterns)) {
            return cached.config();
        }
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOriginPatterns(allowedOriginPatterns);
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        // X-Device-Id: the phone's anonymous id for its daily AI limit (the app on Chrome
        // needs it allowed here, or the browser blocks the request).
        config.setAllowedHeaders(List.of("Authorization", "Content-Type", "Accept", "X-Device-Id"));
        config.setMaxAge(3600L);
        built = new Built(allowedOriginPatterns, config);
        return config;
    }
}
