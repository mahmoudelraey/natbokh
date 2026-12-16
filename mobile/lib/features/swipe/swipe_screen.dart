import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../models/dish.dart';
import '../../state/kitchen_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../state/menu_state.dart';
import '../../widgets/dish_image.dart';

/// One card in the deck: a dish or a sponsored (native ad) slot.
sealed class FeedItem {
  const FeedItem();
}

class DishItem extends FeedItem {
  const DishItem(this.match, {this.tag});
  final DishMatch match;

  /// AI dishes: "مجرَّبة" / "محفوظة" (null for a brand-new one).
  final String? tag;
}

class SponsoredItem extends FeedItem {
  const SponsoredItem();
}

/// Inserts a native ad card after every 3 dishes.
List<FeedItem> buildFeed(List<DishMatch> matches) {
  final feed = <FeedItem>[];
  for (var i = 0; i < matches.length; i++) {
    feed.add(DishItem(matches[i]));
    if ((i + 1) % 3 == 0 && i != matches.length - 1) {
      feed.add(const SponsoredItem());
    }
  }
  return feed;
}

/// The saved dishes that match the picked ingredients, one card at a time.
class SwipeScreen extends ConsumerWidget {
  const SwipeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DishDeck(feed: buildFeed(ref.watch(suggestionsProvider)));
  }
}

/// Dish cards one at a time (full photo, ✕ / menu / ✓), on a dark screen.
/// Used for the saved-dish suggestions and for the AI suggestions.
/// Give it a new key to start again from the first card.
class DishDeck extends ConsumerStatefulWidget {
  const DishDeck({
    super.key,
    required this.feed,
    this.subtitle,
    this.extraAction,
    this.onMealChanged,
    this.empty,
    this.end,
    this.open = false,
  });

  final List<FeedItem> feed;

  /// Small line under the meal (e.g. "✨ اقتراحات ذكية").
  final String? subtitle;

  /// One more header button (e.g. "اقتراحات تانية").
  final Widget? extraAction;

  /// Called after the user picks another meal in the header.
  final ValueChanged<Meal>? onMealChanged;

  /// Shown instead of the cards while there are none (loading, error…).
  /// Default: "خلصت الاقتراحات".
  final Widget? empty;

  /// Shown after the last card; gets "back to the first card".
  final Widget Function(VoidCallback restart)? end;

  /// Asked without ingredients: don't say what's missing.
  final bool open;

  @override
  ConsumerState<DishDeck> createState() => _DishDeckState();
}

class _DishDeckState extends ConsumerState<DishDeck> {
  /// How far to drag the card, or how fast to flick it, to move to another one.
  static const _threshold = 70.0;
  static const _flickSpeed = 600.0;

  int _index = 0;
  Offset _drag = Offset.zero;

  void _skip() => setState(() {
        _index++;
        _drag = Offset.zero;
      });

  void _undo() => setState(() {
        if (_index > 0) _index--;
        _drag = Offset.zero;
      });

  void _cook(FeedItem item) {
    setState(() => _drag = Offset.zero);
    switch (item) {
      case DishItem(:final match):
        context.push('/recipe/${match.dish.id}');
      case SponsoredItem():
        // TODO: open the advertiser's link from the AdMob native ad.
        showSoon(context, 'هنا هيفتح إعلان الراعي');
    }
  }

  /// Adds the dish to "منيو النهارده" and shows the next one.
  void _addToMenu(FeedItem item) {
    if (item case DishItem(:final match)) {
      final menu = ref.read(menuProvider);
      if (!menu.contains(match.dish.id)) {
        ref.read(menuProvider.notifier).add(match.dish);
      }
      showMessage(
        context,
        'اتضافت ${match.dish.name} لمنيو النهارده',
        actionLabel: 'المنيو',
        onAction: () => context.push('/menu'),
        duration: const Duration(seconds: 3),
      );
    }
    _skip();
  }

  void _onPanEnd(DragEndDetails details) {
    final speed = details.velocity.pixelsPerSecond.dx;
    // A quick flick counts too, if it goes the way the card was dragged.
    final flicked = speed.abs() > _flickSpeed && speed.sign == _drag.dx.sign;
    final moved = flicked || _drag.dx.abs() > _threshold;
    // Physical right = next dish, left = previous one. Only a tap picks a dish.
    if (moved && _drag.dx > 0) {
      _skip();
    } else if (moved && _drag.dx < 0) {
      _undo(); // on the first card it just springs back
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  void _pickMeal(Meal current) async {
    final meal = await showModalBottomSheet<Meal>(
      context: context,
      backgroundColor: context.palette.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in Meal.values)
              ListTile(
                leading: Icon(m.icon, color: m == current ? context.palette.limeText : context.palette.muted),
                title: Text(m.label,
                    style: TextStyle(
                        color: context.palette.text,
                        fontSize: 17,
                        fontWeight: m == current ? FontWeight.w800 : FontWeight.w500)),
                trailing: m == current ? Icon(Icons.check_rounded, color: context.palette.limeText) : null,
                onTap: () => Navigator.pop(context, m),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (meal != null && meal != current) {
      ref.read(kitchenProvider.notifier).setMeal(meal);
      setState(() {
        _index = 0;
        _drag = Offset.zero;
      });
      widget.onMealChanged?.call(meal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.feed;
    final meal = ref.watch(kitchenProvider).meal;
    final done = _index >= feed.length;
    final current = done ? null : feed[_index];
    final inMenu = current is DishItem && ref.watch(menuProvider).contains(current.match.dish.id);

    void restart() => setState(() => _index = 0);

    return Scaffold(
      backgroundColor: context.palette.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            children: [
              // Meal (tap to change) · undo · progress · close
              Row(
                children: [
                  Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: Semantics(
                    button: true,
                    label: 'الوجبة: ${meal.label}، دوس عشان تغيّرها',
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _pickMeal(meal),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(meal.icon, color: const Color(0xFF8B8CF6), size: 26),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(meal.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 22, fontWeight: FontWeight.w800, color: context.palette.text)),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.keyboard_arrow_down_rounded, color: context.palette.muted),
                          ],
                        ),
                      ),
                    ),
                  ))),
                  const SizedBox(width: 8),
                  if (widget.extraAction != null) ...[
                    widget.extraAction!,
                    const SizedBox(width: 8),
                  ],
                  _SquareButton(
                    icon: Icons.undo_rounded,
                    tooltip: 'رجّع اللي فات',
                    onTap: _index > 0 ? _undo : null,
                  ),
                  if (feed.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    _ProgressRing(current: done ? feed.length : _index + 1, total: feed.length),
                  ],
                  const SizedBox(width: 8),
                  _SquareButton(
                    icon: Icons.close_rounded,
                    tooltip: 'اقفل',
                    // Home when opened directly (nothing to go back to).
                    onTap: () => context.canPop() ? context.pop() : context.go('/'),
                  ),
                ],
              ),
              if (widget.subtitle != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: Text(widget.subtitle!,
                        style: TextStyle(fontSize: 13.5, color: context.palette.muted)),
                  ),
                ),
              const SizedBox(height: 14),
              Expanded(
                child: done
                    ? (feed.isEmpty && widget.empty != null)
                        ? widget.empty!
                        : widget.end != null && feed.isNotEmpty
                            ? widget.end!(restart)
                            : _EmptyDeck(
                                onRestart: restart,
                                onAskAi: () => context.push('/ai'),
                              )
                    : GestureDetector(
                        onTap: () => _cook(current),
                        onPanUpdate: (d) => setState(() => _drag += d.delta),
                        onPanEnd: _onPanEnd,
                        child: Transform.translate(
                          offset: _drag,
                          child: Transform.rotate(
                            angle: _drag.dx / 900,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _FeedCard(item: current!, open: widget.open),
                                // Says what letting go will do.
                                if (_drag.dx > 30 || (_drag.dx < -30 && _index > 0))
                                  _SwipeStamp(
                                    next: _drag.dx > 0,
                                    strength: ((_drag.dx.abs() - 30) / _threshold).clamp(0, 1).toDouble(),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 18),
              // Physical order like the reference: ✕ (left) · menu · ✓ (right).
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundAction(
                      icon: Icons.close_rounded,
                      color: AppColors.skip,
                      size: 66,
                      tooltip: 'مش النهارده',
                      onTap: done ? null : _skip,
                    ),
                    const SizedBox(width: 26),
                    _RoundAction(
                      icon: inMenu ? Icons.playlist_add_check_rounded : Icons.restaurant_menu_rounded,
                      color: AppColors.menu,
                      size: 54,
                      tooltip: inMenu ? 'موجودة في منيو النهارده' : 'أضف لمنيو النهارده',
                      onTap: done || current is! DishItem ? null : () => _addToMenu(current),
                    ),
                    const SizedBox(width: 26),
                    _RoundAction(
                      icon: Icons.check_rounded,
                      color: AppColors.cook,
                      size: 66,
                      tooltip: 'هطبخ دي',
                      onTap: done ? null : () => _cook(current!),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded-square header button.
class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.palette.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: context.palette.border)),
            child: Icon(icon, size: 22, color: onTap == null ? context.palette.border : context.palette.text),
          ),
        ),
      ),
    );
  }
}

/// "٢/٥" inside a ring that fills as you go through the dishes.
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : current / total;
    return Semantics(
      label: 'أكلة ${arNum(current)} من ${arNum(total)}',
      excludeSemantics: true,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value),
                duration: const Duration(milliseconds: 300),
                builder: (_, v, __) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: 3,
                  backgroundColor: context.palette.border,
                  color: AppColors.cook,
                ),
              ),
            ),
            Text('${arNum(current)}/${arNum(total)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.palette.text)),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.color,
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final double size;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Material(
            color: color,
            shape: const CircleBorder(),
            elevation: 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 6))],
                ),
                child: Icon(icon, color: Colors.white, size: size * 0.46),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "اللي بعدها" / "اللي قبلها" over the card while dragging.
class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp({required this.next, required this.strength});

  final bool next;
  final double strength;

  @override
  Widget build(BuildContext context) {
    const color = AppColors.white;
    return IgnorePointer(
      child: Align(
        alignment: next ? Alignment.topLeft : Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Opacity(
            opacity: 0.35 + 0.65 * strength,
            child: Transform.rotate(
              angle: next ? -0.2 : 0.2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  border: Border.all(color: color, width: 3),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.black26,
                ),
                child: Text(next ? 'اللي بعدها' : 'اللي قبلها',
                    style: const TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.item, this.open = false});

  final FeedItem item;
  final bool open;

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      DishItem(:final match, :final tag) => _DishCard(match: match, tag: tag, open: open),
      SponsoredItem() => const _CardFrame(
          picture: ColoredBox(
            color: Color(0xFF2A2F3D),
            child: Center(child: Icon(Icons.campaign_outlined, size: 90, color: Color(0x55FFFFFF))),
          ),
          chips: [_Chip(icon: Icons.campaign_outlined, text: 'إعلان')],
          title: 'وصفة من [اسم المعلن]',
          description: 'إعلان أصلي من AdMob بنفس شكل الكروت',
        ),
    };
  }
}

class _DishCard extends StatelessWidget {
  const _DishCard({required this.match, this.tag, this.open = false});

  final DishMatch match;
  final String? tag;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final dish = match.dish;
    final total = dish.ingredients.length;
    final have = total - match.missing.length;
    return _CardFrame(
      picture: DishPhoto(dish: dish, platePosition: const Alignment(0, -0.4)),
      chips: [
        _Chip(icon: Icons.schedule_rounded, text: '${arNum(dish.minutes)} دقيقة'),
        _Chip(icon: Icons.people_alt_outlined, text: '${arNum(dish.baseServings)} أفراد'),
        if (!open)
          _Chip(
            icon: match.isComplete ? Icons.check_circle_rounded : Icons.donut_large_rounded,
            text: 'تطابق ${arNum(match.percent)}٪',
            highlight: match.isComplete,
          ),
        if (tag != null) _Chip(icon: Icons.verified_outlined, text: tag!),
      ],
      title: dish.name,
      description: dish.subtitle,
      footer: [
        _FooterInfo(
          icon: Icons.kitchen_outlined,
          text: open
              ? '${arNum(total)} مكونات'
              : match.isComplete
                  ? 'كل المكونات عندك'
                  : 'عندك ${arNum(have)} من ${arNum(total)} مكون',
        ),
        _FooterInfo(icon: Icons.signal_cellular_alt_rounded, text: dish.level),
      ],
      missing: open ? const [] : match.missing,
    );
  }
}

/// Full-photo card: picture behind, dark fade at the bottom with the details.
class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.picture,
    required this.chips,
    required this.title,
    required this.description,
    this.footer = const [],
    this.missing = const [],
  });

  final Widget picture;
  final List<Widget> chips;
  final String title;
  final String description;
  final List<Widget> footer;
  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            picture,
            // Dark fade so the white text is always readable.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.38, 0.62, 1],
                  colors: [Color(0x00000000), Color(0xB3000000), Color(0xF20B0D14)],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: chips),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.2,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, height: 1.4, color: AppColors.onPhotoMuted),
                    ),
                  ],
                  if (missing.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ناقصك: ${missing.join('، ')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFFFFB199)),
                    ),
                  ],
                  if (footer.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(spacing: 18, runSpacing: 6, children: footer),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text, this.highlight = false});

  final IconData icon;
  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? AppColors.lime : const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: highlight ? AppColors.ink : Colors.white),
          const SizedBox(width: 5),
          Text(text,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: highlight ? AppColors.ink : Colors.white)),
        ],
      ),
    );
  }
}

class _FooterInfo extends StatelessWidget {
  const _FooterInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.onPhotoMuted),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.onPhotoMuted)),
      ],
    );
  }
}

class _EmptyDeck extends StatelessWidget {
  const _EmptyDeck({required this.onRestart, required this.onAskAi});

  final VoidCallback onRestart;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.restaurant_menu_rounded, size: 48, color: context.palette.muted),
        const SizedBox(height: 12),
        Text('خلصت الاقتراحات',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.palette.text)),
        const SizedBox(height: 6),
        Text('زوّد مكونات أو غيّر الوجبة عشان تطلع أكلات تانية',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: context.palette.muted)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onAskAi,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('اسأل المساعد الذكي'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(220, 52),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => context.push('/dishes'),
          style: OutlinedButton.styleFrom(
            foregroundColor: context.palette.text,
            side: BorderSide(color: context.palette.border),
          ),
          child: const Text('اختار من كل الأكلات'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: onRestart,
          style: OutlinedButton.styleFrom(
            foregroundColor: context.palette.text,
            side: BorderSide(color: context.palette.border),
          ),
          child: const Text('رجّعني لأول كارت'),
        ),
      ],
    );
  }
}
