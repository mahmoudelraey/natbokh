package sa.natbokh.api.common.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.security.crypto.factory.PasswordEncoderFactories;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.security.web.SecurityFilterChain;
import sa.natbokh.api.settings.model.AppSettings;
import sa.natbokh.api.settings.service.SettingsService;

/**
 * - Public: everything the mobile app reads (GET /api/v1/...), Swagger, health.
 * - Admin only: /api/v1/admin/** (HTTP Basic, stateless; use HTTPS in production).
 *
 * The admin account lives in the settings (database, admin → الإعدادات). On the first start it is
 * copied from app.admin.username / app.admin.password (env ADMIN_USERNAME / ADMIN_PASSWORD).
 */
@Configuration
@EnableWebSecurity
public class SecurityConfig {

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(csrf -> csrf.disable()) // stateless token-style API, no cookies
                .cors(Customizer.withDefaults())
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                        .anyRequest().permitAll())
                .httpBasic(basic -> basic.authenticationEntryPoint(jsonUnauthorized()));
        return http.build();
    }

    /**
     * 401 as JSON, without the "WWW-Authenticate: Basic" header, so the browser
     * doesn't pop up its own login dialog over the admin app.
     */
    private static AuthenticationEntryPoint jsonUnauthorized() {
        return (request, response, ex) -> {
            response.setStatus(401);
            response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
            response.getWriter().write(
                    "{\"title\":\"Unauthorized\",\"status\":401,\"detail\":\"Wrong username or password\"}");
        };
    }

    /**
     * The one admin account, read from the settings on every login, so a new username or
     * password from الإعدادات works at once. The password is stored as a hash.
     */
    @Bean
    public UserDetailsService adminUser(SettingsService settings) {
        return username -> {
            AppSettings s = settings.current();
            if (!s.adminUsername().equals(username)) {
                throw new UsernameNotFoundException("Unknown user");
            }
            return User.withUsername(s.adminUsername())
                    .password(s.adminPasswordHash())
                    .roles("ADMIN")
                    .build();
        };
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return PasswordEncoderFactories.createDelegatingPasswordEncoder();
    }
}
