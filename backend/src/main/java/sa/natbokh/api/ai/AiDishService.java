package sa.natbokh.api.ai;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import sa.natbokh.api.images.ImageStorage;
import sa.natbokh.api.settings.SettingsService;
import sa.natbokh.api.service.NotFoundException;
import sa.natbokh.api.web.dto.AiDtos.AdminAiDishDto;
import sa.natbokh.api.web.dto.AiDtos.FeedbackRequest;
import sa.natbokh.api.web.dto.AiDtos.FeedbackResult;
import sa.natbokh.api.web.dto.Dtos.CookStepDto;

import java.util.List;
import java.util.Optional;
import java.util.function.Supplier;

/**
 * Feedback from users who cooked an AI dish, the automatic trust rules, and the
 * admin's review actions.
 */
@Service
public class AiDishService {

    private static final Logger log = LoggerFactory.getLogger(AiDishService.class);

    private final AiDishStore store;
    /** Read on every vote: the admin can change the trust rules without a restart. */
    private final Supplier<AiProperties.Trust> trust;

    /** Deletes photos of dishes that were removed or got new ones (null in tests). */
    private final ImageStorage images;

    @Autowired
    public AiDishService(AiDishStore store, SettingsService settings, ImageStorage images) {
        this(store, () -> settings.current().trust(), images);
    }

    AiDishService(AiDishStore store, Supplier<AiProperties.Trust> trust) {
        this(store, trust, null);
    }

    AiDishService(AiDishStore store, Supplier<AiProperties.Trust> trust, ImageStorage images) {
        this.store = store;
        this.trust = trust;
        this.images = images;
    }

    public FeedbackResult feedback(String dishId, FeedbackRequest req) {
        AiDishStore.StoredDish dish = store.find(dishId)
                .orElseThrow(() -> new NotFoundException("الأكلة دي مش محفوظة"));

        AiProperties.Trust trust = this.trust.get();
        int totalStepSeconds = dish.dish().steps() == null ? 0
                : dish.dish().steps().stream().mapToInt(CookStepDto::seconds).sum();
        boolean valid = AiTrustRules.isRealCompletion(trust, req.completed(), req.seconds(), totalStepSeconds);

        AiDishStore.Counts c = store.recordFeedback(
                dishId, req.deviceId().strip(), req.completed(), req.seconds(), valid, req.liked());

        AiDishStatus next = AiTrustRules.decide(
                trust, c.status(), c.adminLocked(), c.completions(), c.likes(), c.dislikes());
        if (next != c.status()) {
            store.setStatus(dishId, next, false);
            log.info("AI dish {} ({}) {} -> {} [completions={}, 👍={}, 👎={}]", dishId, dish.dish().name(),
                    c.status(), next, c.completions(), c.likes(), c.dislikes());
        }
        return new FeedbackResult(next, valid, c.completions(), c.likes(), c.dislikes());
    }

    // ---- Admin ----

    public List<AdminAiDishDto> list(AiDishStatus status) {
        return store.listForAdmin(status).stream()
                .map(r -> new AdminAiDishDto(r.id(), r.provider(), r.status(), r.adminLocked(),
                        r.timesSuggested(), r.completions(), r.likes(), r.dislikes(), r.createdAt(), r.dish()))
                .toList();
    }

    /** The admin's choice wins over the automatic rules (except PENDING, which hands control back). */
    public void setStatus(String id, AiDishStatus status) {
        store.find(id).orElseThrow(() -> new NotFoundException("AI dish not found: " + id));
        store.setStatus(id, status, status != AiDishStatus.PENDING);
    }

    public void delete(String id) {
        Optional<AiDishStore.StoredDish> old = store.find(id);
        if (!store.delete(id)) {
            throw new NotFoundException("AI dish not found: " + id);
        }
        old.ifPresent(d -> {
            forgetImage(d.dish().cardImage(), null);
            forgetImage(d.dish().heroImage(), null);
        });
    }

    /** Photos for a saved AI dish (uploaded from the admin). Replaced photos leave the folder. */
    public void setImages(String id, String cardImage, String heroImage) {
        AiDishStore.StoredDish old = store.find(id)
                .orElseThrow(() -> new NotFoundException("AI dish not found: " + id));
        String card = cardImage == null || cardImage.isBlank() ? null : cardImage.trim();
        String hero = heroImage == null || heroImage.isBlank() ? null : heroImage.trim();
        store.setImages(id, card, hero);
        forgetImage(old.dish().cardImage(), card);
        forgetImage(old.dish().heroImage(), hero);
    }

    private void forgetImage(String oldAddress, String newAddress) {
        if (images != null) {
            images.replaced(oldAddress, newAddress);
        }
    }
}
