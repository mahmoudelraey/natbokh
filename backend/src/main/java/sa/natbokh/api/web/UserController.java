package sa.natbokh.api.web;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import sa.natbokh.api.user.CookedEntry;
import sa.natbokh.api.user.UserAccount;
import sa.natbokh.api.user.UserService;
import sa.natbokh.api.web.dto.UserDtos.CookedDto;
import sa.natbokh.api.web.dto.UserDtos.CookedRequest;
import sa.natbokh.api.web.dto.UserDtos.HistoryDto;
import sa.natbokh.api.web.dto.UserDtos.LoginRequest;
import sa.natbokh.api.web.dto.UserDtos.LoginResponse;
import sa.natbokh.api.web.dto.UserDtos.TrendingDto;
import sa.natbokh.api.web.dto.UserDtos.UserDto;

/**
 * Mobile-number login and "أكلاتي" (dishes the user cooked).
 * The app sends "Authorization: Bearer &lt;token&gt;" from the login answer.
 */
@RestController
@RequestMapping("/api/v1")
public class UserController {

    private final UserService users;

    public UserController(UserService users) {
        this.users = users;
    }

    @PostMapping("/auth/login")
    public LoginResponse login(@Valid @RequestBody LoginRequest body, HttpServletRequest request) {
        UserService.Session s = users.login(body.phone(), body.name(), request.getRemoteAddr());
        return new LoginResponse(s.token(), toDto(s.user()));
    }

    @PostMapping("/auth/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth) {
        users.logout(auth);
    }

    @GetMapping("/me")
    public UserDto me(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth) {
        return toDto(users.authenticate(auth));
    }

    /** Deletes the account and all its history. */
    @DeleteMapping("/me")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteMe(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth) {
        users.deleteAccount(users.authenticate(auth));
    }

    /** Dishes cooked in the last two weeks, newest first. The app groups them by week and day. */
    @GetMapping("/me/cooked")
    public HistoryDto history(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth) {
        UserAccount user = users.authenticate(auth);
        return new HistoryDto(users.history(user).stream().map(this::toDto).toList());
    }

    /**
     * A cook by someone not logged in (header X-Device-Id: the app's anonymous id).
     * Only counts on "الأكتر طبخاً النهارده"; log in to keep it in "وصفاتي".
     */
    @PostMapping("/cooked")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cookedAnonymously(@RequestHeader(value = "X-Device-Id", required = false) String deviceId,
                                  @Valid @RequestBody CookedRequest body, HttpServletRequest request) {
        users.recordAnonymousCook(deviceId, request.getRemoteAddr(), body.dishId(), body.dish());
    }

    @PostMapping("/me/cooked")
    @ResponseStatus(HttpStatus.CREATED)
    public CookedDto cooked(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth,
                            @Valid @RequestBody CookedRequest body) {
        UserAccount user = users.authenticate(auth);
        return toDto(users.recordCooked(user, body.dishId(), body.dish()));
    }

    @DeleteMapping("/me/cooked/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteCooked(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth,
                             @PathVariable long id) {
        users.deleteCooked(users.authenticate(auth), id);
    }

    /** "الأكتر طبخاً النهارده" on the home screen. Public: no login needed to see it. */
    @GetMapping("/cooked/today")
    public List<TrendingDto> trendingToday() {
        return users.trendingToday().stream().map(t -> new TrendingDto(t.dish(), t.cooks())).toList();
    }

    private static UserDto toDto(UserAccount u) {
        return new UserDto(u.phone(), u.name());
    }

    private CookedDto toDto(CookedEntry e) {
        return new CookedDto(e.id(), e.dishId(), e.dishName(), e.cookedAt(), users.dishOf(e));
    }
}
