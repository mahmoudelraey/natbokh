package sa.natbokh.api.admin.controller;

import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.admin.dto.AdminAccountDtos.MeDto;

/** The admin web app's own account. Role ADMIN (SecurityConfig). */
@RestController
@RequestMapping("/api/v1/admin")
public class AdminAccountController {

    /** Used by the admin app's login screen to check the credentials. */
    @GetMapping("/me")
    public MeDto me(Authentication auth) {
        return new MeDto(auth.getName());
    }
}
