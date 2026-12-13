package sa.natbokh.api.favorite.controller;

import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.favorite.dto.FavoriteDtos.FavoriteDish;
import sa.natbokh.api.favorite.dto.FavoriteDtos.FavoriteRequest;
import sa.natbokh.api.favorite.service.FavoriteService;
import sa.natbokh.api.user.service.UserService;

import java.util.List;

/** "المفضلة" on the account (logged in only). */
@RestController
@RequestMapping("/api/v1/me/favorites")
public class FavoriteController {

    private final FavoriteService favorites;
    private final UserService users;

    public FavoriteController(FavoriteService favorites, UserService users) {
        this.favorites = favorites;
        this.users = users;
    }

    @GetMapping
    public List<FavoriteDish> favorites(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth) {
        return favorites.favorites(users.authenticate(auth));
    }

    @PutMapping("/{dishId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void add(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth,
                    @PathVariable String dishId, @RequestBody(required = false) FavoriteRequest body) {
        favorites.add(users.authenticate(auth), dishId, body == null ? null : body.dish());
    }

    @DeleteMapping("/{dishId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void remove(@RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String auth,
                       @PathVariable String dishId) {
        favorites.remove(users.authenticate(auth), dishId);
    }
}
