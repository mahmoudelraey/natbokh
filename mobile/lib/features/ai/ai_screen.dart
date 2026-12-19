import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../models/dish.dart';
import '../../state/ai_state.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/ad_banner_slot.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';
import '../swipe/swipe_screen.dart';

/// "اقتراحات ذكية": new recipes from the local AI model, based on what the
/// user has. Opening an AI dish uses the same recipe and cook screens.
class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key, this.open = false, this.combo = false, this.dish});

  /// "اقترح عليّا على طول": no ingredients, the AI chooses for the meal and mood.
  final bool open;

  /// "اقترح منيو كامل": full meals of 2–3 dishes (soup + main + side…).
  final bool combo;

  /// The recipe of one dish by name (searched for, not found).
  final String? dish;

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen> {
  @override
  void initState() {
    super.initState();
    // Start right away; reuses the last answer if nothing changed.
    Future.microtask(() => _refetch());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ai = ref.watch(aiProvider);
    final kitchen = ref.watch(kitchenProvider);

    // Single dishes: the same card deck as the saved-dish suggestions.
    // (Full meals stay a list: each card is 2–3 dishes.)
    if (!widget.combo) return _deck(ai);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'اقفل',
                    size: 56,
                    onTap: () => context.pop(),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.auto_awesome, size: 20, color: p.limeText),
                            const SizedBox(width: 6),
                            Text('اقتراحات ذكية',
                                style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: p.text)),
                          ],
                        ),
                        Text(
                          widget.dish != null
                              ? 'وصفة «${widget.dish}»'
                              : widget.combo
                              ? '${kitchen.meal.label} · ${kitchen.mood.label} · منيو كامل'
                              : widget.open
                              ? '${kitchen.meal.label} · ${kitchen.mood.label} · من غير مكونات'
                              : '${kitchen.meal.label} · ${kitchen.mood.label} · ${arNum(kitchen.selected.length)} مكونات',
                          style: TextStyle(fontSize: 14, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'اقتراحات تانية',
                    size: 56,
                    // Disabled when today's AI limit is used up (it would replace the
                    // dishes on screen with an error).
                    onTap: ai.status == AiStatus.loading || ai.loadingMore || ai.limitReached
                        ? null
                        : () => _refetch(force: true),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ai.results.isNotEmpty
                    ? Builder(builder: (context) {
                        // Full meals: one card per meal; otherwise one card per dish.
                        final meals = ai.combo ? groupMeals(ai.results) : const <List<AiResult>>[];
                        final count = ai.combo ? meals.length : ai.results.length;
                        return ListView.separated(
                        itemCount: count + 1,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, i) {
                          if (i == count) {
                            if (ai.status == AiStatus.loading && ai.pending > 0) {
                              return const _StillThinking();
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (ai.status == AiStatus.done && widget.dish == null)
                                  _LoadMore(
                                    state: ai,
                                    onTap: () => ref.read(aiProvider.notifier).loadMore(),
                                  ),
                                const _Disclaimer(),
                                // Banner at the end of the list, away from the buttons.
                                const AdBannerSlot(topPadding: 20),
                              ],
                            );
                          }
                          if (ai.combo) {
                            return _MealCard(number: i + 1, dishes: meals[i]);
                          }
                          final r = ai.results[i];
                          return _AiDishCard(
                            match: r.match,
                            tag: r.tag,
                            open: ai.open,
                            emoji: ref.watch(catalogProvider).emoji,
                            onTap: () => context.push('/recipe/${r.match.dish.id}'),
                          );
                        },
                      );
                      })
                    : switch (ai.status) {
                        AiStatus.error => _ErrorView(
                            message: ai.error ?? 'حصلت مشكلة',
                            onRetry: ai.limitReached
                                ? null
                                : () => _refetch(force: true),
                          ),
                        _ => const _Thinking(),
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _AiScreenState {
  void _refetch({bool force = false}) => widget.dish != null
      ? ref.read(aiProvider.notifier).fetchNamed(widget.dish!, force: force)
      : ref.read(aiProvider.notifier).fetch(force: force, open: widget.open, combo: widget.combo);

  Widget _deck(AiState ai) {
    final busy = ai.status == AiStatus.loading || ai.loadingMore || ai.limitReached;
    return DishDeck(
      // A new answer starts again from the first card.
      key: ValueKey(ai.requestKey),
      feed: [for (final r in ai.results) DishItem(r.match, tag: r.tag)],
      open: ai.open,
      subtitle: widget.dish != null
          ? '✨ وصفة «${widget.dish}»'
          : widget.open ? '✨ اقتراحات ذكية · من غير مكونات' : '✨ اقتراحات ذكية بالمكونات اللي اخترتها',
      onMealChanged: (_) => _refetch(),
      extraAction: CircleIconButton(
        icon: Icons.refresh_rounded,
        tooltip: 'اقتراحات تانية',
        size: 44,
        // Disabled when today's AI limit is used up (it would replace the
        // dishes on screen with an error).
        onTap: busy ? null : () => _refetch(force: true),
      ),
      empty: switch (ai.status) {
        AiStatus.error => _ErrorView(
            message: ai.error ?? 'حصلت مشكلة',
            onRetry: ai.limitReached ? null : () => _refetch(force: true),
          ),
        _ => const _Thinking(),
      },
      // After the last card: more dishes (they join the deck), or start over.
      end: (restart) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            if (ai.status == AiStatus.loading && ai.pending > 0)
              const _StillThinking()
            else if (ai.status == AiStatus.done && widget.dish == null)
              _LoadMore(state: ai, onTap: () => ref.read(aiProvider.notifier).loadMore()),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: restart,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('رجّعني لأول كارت'),
            ),
            const SizedBox(height: 12),
            const _Disclaimer(),
            const AdBannerSlot(topPadding: 20),
          ],
        ),
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      // Scrolls instead of overflowing on short windows.
      child: SingleChildScrollView(
       child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: p.limeGlow, blurRadius: 40)],
            ),
            child: const Icon(Icons.auto_awesome, size: 44, color: AppColors.ink),
          ),
          const SizedBox(height: 26),
          Text('المساعد بيفكّر في وصفات من اللي عندك…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 8),
          Text(
              'هنعرض أول اقتراحات توصل، والباقي هيتضاف تحتها',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.muted)),
          const SizedBox(height: 24),
          SizedBox(
            width: 160,
            child: LinearProgressIndicator(
              color: AppColors.lime,
              backgroundColor: p.surface2,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
       ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  /// Null: no retry (today's AI limit is used up).

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 52, color: p.muted),
          const SizedBox(height: 14),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, height: 1.5, color: p.text)),
          if (onRetry != null) const SizedBox(height: 18),
          if (onRetry != null)
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('جرّب تاني'),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.text,
              side: BorderSide(color: p.borderStrong),
            ),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => context.push('/dishes'),
            icon: const Icon(Icons.menu_book_rounded),
            label: const Text('اختار من كل الأكلات'),
          ),
        ],
      ),
    );
  }
}

class _AiDishCard extends StatelessWidget {
  const _AiDishCard({
    required this.match,
    required this.tag,
    required this.emoji,
    required this.onTap,
    this.open = false,
  });

  final DishMatch match;

  /// Asked without ingredients: list what the dish needs instead of "ناقصك".
  final bool open;

  /// "مجرَّبة" / "محفوظة", or null for a brand-new AI dish.
  final String? tag;
  final Map<String, String> emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dish = match.dish;
    return Material(
      color: dish.cardColor,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              DishThumb(dish: dish, size: 96),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xD916161A),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome, size: 14, color: AppColors.lime),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text('تطابق ${arNum(match.percent)}٪',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lime)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('${tag != null ? '$tag · ' : ''}${arNum(dish.minutes)} د',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFFC4C4CA))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(dish.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.white)),
                      Text(dish.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Color(0xFFC4C4CA))),
                      if (open) ...[
                        const SizedBox(height: 8),
                        Text(
                          'محتاج: ${dish.ingredients.map((i) => '${emoji[i.name] ?? ''}${i.name}').join('، ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Color(0xFFC4C4CA)),
                        ),
                      ] else if (match.missing.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'ناقصك: ${match.missing.map((m) => '${emoji[m] ?? ''}$m').join('، ')}',
                          style: const TextStyle(fontSize: 13, color: Color(0xFFFF9C80)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full meals: dishes with the same meal number, in the order they came.
/// Dishes without a number each become their own "meal".
List<List<AiResult>> groupMeals(List<AiResult> results) {
  final groups = <Object, List<AiResult>>{};
  var single = 0;
  for (final r in results) {
    final key = r.meal ?? 'single-${single++}';
    groups.putIfAbsent(key, () => []).add(r);
  }
  return groups.values.toList();
}

/// One suggested full meal: its dishes (with course) and "أضف المنيو كله".
class _MealCard extends ConsumerWidget {
  const _MealCard({required this.number, required this.dishes});

  final int number;
  final List<AiResult> dishes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final menu = ref.watch(menuProvider);
    final allIn = dishes.every((d) => menu.contains(d.match.dish.id));
    final minutes = dishes.fold<int>(0, (m, d) => m > d.match.dish.minutes ? m : d.match.dish.minutes);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.restaurant_menu_rounded, color: p.limeText),
              const SizedBox(width: 8),
              Expanded(
                child: Text('منيو ${arNum(number)}',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
              ),
              Text('${arNum(dishes.length)} ${dishes.length == 2 ? 'أكلتين' : 'أكلات'} · حوالي ${arNum(minutes)} د',
                  style: TextStyle(fontSize: 13, color: p.muted)),
            ],
          ),
          const SizedBox(height: 10),
          for (final d in dishes) ...[
            Material(
              color: p.surface2,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => context.push('/recipe/${d.match.dish.id}'),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 14, 8),
                  child: Row(
                    children: [
                      DishThumb(dish: d.match.dish, size: 56),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (d.course != null)
                              Text(d.course!,
                                  style: TextStyle(fontSize: 12, color: p.muted)),
                            Text(d.match.dish.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                          ],
                        ),
                      ),
                      if (menu.contains(d.match.dish.id))
                        const Icon(Icons.check_circle_rounded, color: AppColors.cook, size: 22)
                      else
                        Text('${arNum(d.match.dish.minutes)} د',
                            style: TextStyle(fontSize: 13, color: p.muted)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          PrimaryCta(
            compact: true,
            label: allIn ? 'في منيو النهارده ✓' : 'أضف المنيو كله',
            icon: allIn ? Icons.restaurant_menu_rounded : Icons.playlist_add_rounded,
            onTap: allIn
                ? () => context.push('/menu')
                : () {
                    final added = ref
                        .read(menuProvider.notifier)
                        .addAll([for (final d in dishes) (d.match.dish, d.course)]);
                    showSoon(context,
                        added == 0 ? 'الأكلات دي في المنيو بالفعل' : 'اتضاف ${arNum(added)} لمنيو النهارده 🍽');
                  },
          ),
        ],
      ),
    );
  }
}

/// "اقتراحات أكتر": adds new dishes under the list. Shows today's remaining
/// AI requests, and turns into a note when they are used up.
class _LoadMore extends StatelessWidget {
  const _LoadMore({required this.state, required this.onTap});

  final AiState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: _StillThinking(text: 'بندوّر على أكلات تانية… هتنزل تحت أول ما توصل'),
      );
    }
    final remaining = state.remaining;
    final note = state.moreMessage ??
        (state.limitReached
            ? 'خلصت اقتراحات الذكاء الاصطناعي بتاعة النهارده، ارجع بكرة ✨'
            : remaining == null
                ? null
                : 'باقيلك ${arNum(remaining)} ${remaining == 1 ? 'طلب' : remaining == 2 ? 'طلبين' : 'طلبات'} النهارده');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!state.limitReached)
            Semantics(
              button: true,
              label: 'اقتراحات أكتر بالذكاء الاصطناعي',
              excludeSemantics: true,
              child: Material(
                color: p.surface,
                borderRadius: BorderRadius.circular(28),
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: onTap,
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.green.withValues(alpha: 0.55), width: 1.4),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.auto_awesome, size: 20, color: p.limeText),
                        const SizedBox(width: 8),
                        Text('اقتراحات أكتر',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                note,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: state.limitReached ? p.coralText : p.muted,
                  fontWeight: state.limitReached ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shown under the first dishes while slower providers are still working.
class _StillThinking extends StatelessWidget {
  const _StillThinking({this.text = 'لسه بنجهّز اقتراحات تانية… هتظهر هنا أول ما توصل'});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.lime),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, height: 1.4, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'الوصفات دي معمولة بالذكاء الاصطناعي. راجع المقادير وأوقات الطبخ قبل ما تبدأ.',
              style: TextStyle(fontSize: 13, height: 1.5, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}
