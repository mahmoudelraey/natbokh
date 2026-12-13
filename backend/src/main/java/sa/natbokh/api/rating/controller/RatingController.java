package sa.natbokh.api.rating.controller;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.common.exception.UnauthorizedException;
import sa.natbokh.api.rating.dto.RatingDtos.RateRequest;
import sa.natbokh.api.rating.dto.RatingDtos.Ratings;
import sa.natbokh.api.rating.service.RatingService;
import sa.natbokh.api.user.model.UserAccount;
import sa.natbokh.api.user.service.UserService;

/** Star ratings with comments on a dish. */
@RestController
@RequestMapping("/api/v1/dishes/{id}/ratings")
public class RatingController {

    private final RatingService ratings;
    private final UserService users;

    public RatingController(RatingService ratings, UserService users) {
        this.ratings = ratings;
        this.users = users;
    }

    /** Average, count and newest comments (recipe page). Public. */
    @GetMapping
    public Ratings ratings(@PathVariable String id) {
        return ratings.ratings(id);
    }

    /**
     * "قيّم الأكلة" after cooking. Header X-Device-Id (the app's anonymous id): one rating per
     * phone per dish. Logged in (Authorization) = the first name is shown with the comment.
     */
    @PostMapping
    public Ratings rate(@PathVariable String id,
                        @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
                        @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth,
                        @Valid @RequestBody RateRequest body, HttpServletRequest request) {
        return ratings.rate(id, deviceId, userOrNull(auth), request.getRemoteAddr(), body.stars(), body.comment(),
                body.dish());
    }

    private UserAccount userOrNull(String auth) {
        if (auth == null) {
            return null;
        }
        try {
            return users.authenticate(auth);
        } catch (UnauthorizedException e) {
            return null; // rating still counts, just without a name
        }
    }
}
