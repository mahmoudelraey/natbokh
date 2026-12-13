package sa.natbokh.api.rating.controller;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.rating.model.Rating;
import sa.natbokh.api.rating.service.RatingService;

import java.util.List;

/** Ratings and comments from the app, for the admin to read and remove. Role ADMIN (SecurityConfig). */
@RestController
@RequestMapping("/api/v1/admin/ratings")
public class AdminRatingController {

    private final RatingService ratings;

    public AdminRatingController(RatingService ratings) {
        this.ratings = ratings;
    }

    /** Newest first (last 300). ?comments=true: only those with a comment. */
    @GetMapping
    public List<Rating> list(@RequestParam(defaultValue = "false") boolean comments) {
        return ratings.recentForAdmin(comments);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable long id) {
        ratings.delete(id);
    }
}
