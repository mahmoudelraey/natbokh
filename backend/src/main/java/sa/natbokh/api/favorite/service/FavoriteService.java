package sa.natbokh.api.favorite.service;

import org.springframework.stereotype.Service;
import sa.natbokh.api.catalog.dto.CatalogDtos.DishDto;
import sa.natbokh.api.catalog.service.DishLookup;
import sa.natbokh.api.common.exception.BadRequestException;
import sa.natbokh.api.favorite.dto.FavoriteDtos.FavoriteDish;
import sa.natbokh.api.favorite.repository.FavoriteRepository;
import sa.natbokh.api.user.model.UserAccount;

import java.time.Clock;
import java.util.List;
import java.util.Objects;

/** "المفضلة" on the account. */
@Service
public class FavoriteService {

    static final int MAX_FAVORITES = 500;

    private final FavoriteRepository favorites;
    private final DishLookup dishes;
    private final Clock clock = Clock.systemUTC();

    public FavoriteService(FavoriteRepository favorites, DishLookup dishes) {
        this.favorites = favorites;
        this.dishes = dishes;
    }

    public List<FavoriteDish> favorites(UserAccount user) {
        return favorites.favorites(user.id(), MAX_FAVORITES).stream()
                .map(f -> dishes.currentOrCopy(f.dishId(), f.dishJson())
                        .map(d -> new FavoriteDish(d, f.addedAt())).orElse(null))
                .filter(Objects::nonNull)
                .toList();
    }

    public void add(UserAccount user, String dishId, DishDto clientDish) {
        DishDto dish = dishes.resolve(dishId, clientDish);
        if (favorites.count(user.id()) >= MAX_FAVORITES) {
            throw new BadRequestException("المفضلة مليانة، شيل حاجات قديمة الأول");
        }
        favorites.add(user.id(), dishId, DishLookup.nameOf(dish), dishes.toJson(dish), clock.instant());
    }

    public void remove(UserAccount user, String dishId) {
        favorites.remove(user.id(), dishId);
    }
}
