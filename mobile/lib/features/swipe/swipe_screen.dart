import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../models/dish.dart';
import '../../state/kitchen_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// One card in the deck: a dish or a sponsored (native ad) slot.
sealed class FeedItem {
  const FeedItem();
}

class DishItem extends FeedItem {
  const DishItem(this.match);
  final DishMatch match;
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

class SwipeScreen extends ConsumerStatefulWidget {
  const SwipeScreen({super.key});

  @override
  ConsumerState<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends ConsumerState<SwipeScreen> {
  static const _threshold = 110.0;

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

  void _like(FeedItem item) {
    setState(() => _drag = Offset.zero);
    switch (item) {
      case DishItem(:final match):
        context.push('/recipe/${match.dish.id}');
      case SponsoredItem():
        // TODO: open the advertiser's link from the AdMob native ad.
        showSoon(context, 'هنا هيفتح إعلان الراعي');
    }
  }

  void _onPanEnd(FeedItem item) {
    // "اسحب يمين لو عجبتك" — physical right = like.
    if (_drag.dx > _threshold) {
      _like(item);
    } else if (_drag.dx < -_threshold) {
      _skip();
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final feed = buildFeed(ref.watch(suggestionsProvider));
    final meal = ref.watch(kitchenProvider).meal;
    final done = _index >= feed.length;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
          child: Column(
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
                        Text(meal.pickTitle,
                            style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: p.text)),
                        Text(
                          done
                              ? 'خلصت الاقتراحات'
                              : '${arNum(_index + 1)} من ${arNum(feed.length)}',
                          style: TextStyle(fontSize: 14, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.auto_awesome,
                    tooltip: 'اقتراحات ذكية',
                    size: 56,
                    background: p.limeDeep,
                    iconColor: p.limeText,
                    bordered: false,
                    onTap: () => context.push('/ai'),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Expanded(
                child: done
                    ? _EmptyDeck(
                        onRestart: () => setState(() => _index = 0),
                        onAskAi: () => context.push('/ai'),
                      )
                    : Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Cards peeking out behind, on the trailing side.
                          _BackCard(
                              color: p.stack2, offset: 26, angle: -0.035),
                          _BackCard(
                              color: p.stack1, offset: 13, angle: -0.018),
                          Positioned.fill(
                            child: GestureDetector(
                              onPanUpdate: (d) =>
                                  setState(() => _drag += d.delta),
                              onPanEnd: (_) => _onPanEnd(feed[_index]),
                              child: Transform.translate(
                                offset: _drag,
                                child: Transform.rotate(
                                  angle: _drag.dx / 700,
                                  child: _FeedCard(item: feed[_index]),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleIconButton(
                    icon: Icons.undo_rounded,
                    tooltip: 'رجّع اللي فات',
                    size: 60,
                    iconColor: p.muted,
                    onTap: _undo,
                  ),
                  const SizedBox(width: 16),
                  CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'مش النهارده',
                    size: 76,
                    background: p.surface,
                    iconColor: AppColors.coral,
                    onTap: done ? null : _skip,
                  ),
                  const SizedBox(width: 16),
                  CircleIconButton(
                    icon: Icons.favorite_rounded,
                    tooltip: 'هطبخ دي',
                    size: 84,
                    background: AppColors.lime,
                    iconColor: AppColors.ink,
                    bordered: false,
                    glow: p.limeGlow,
                    onTap: done ? null : () => _like(feed[_index]),
                  ),
                  const SizedBox(width: 16),
                  CircleIconButton(
                    icon: Icons.calendar_today_outlined,
                    tooltip: 'أضف لخطة الأسبوع',
                    size: 60,
                    iconColor: p.muted,
                    onTap: () => showSoon(context, 'خطة الأسبوع قريبًا'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const SectionLabel('اسحب يمين لو عجبتك، شمال لو مش النهارده',
                  size: 15),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackCard extends StatelessWidget {
  const _BackCard({
    required this.color,
    required this.offset,
    required this.angle,
  });

  final Color color;
  final double offset;
  final double angle;

  @override
  Widget build(BuildContext context) {
    // Shifted toward the end side (left in RTL) like the design.
    return PositionedDirectional(
      top: offset * 2.4,
      bottom: -offset * 0.9,
      start: offset * 1.4,
      end: -offset,
      child: Transform.rotate(
        angle: angle,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(40),
          ),
        ),
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      DishItem(:final match) => _CardShell(
          color: match.dish.cardColor,
          badge: 'تطابق ${arNum(match.percent)}٪',
          badgeIcon: match.isComplete ? Icons.check_rounded : null,
          corner: '${arNum(match.dish.minutes)} دقيقة',
          dish: match.dish,
          title: match.dish.name,
          meta: match.isComplete
              ? '${arNum(match.dish.baseServings)} أفراد · ${match.dish.level} · كل المكونات عندك'
              : '${arNum(match.dish.baseServings)} أفراد · ناقصك: ${match.missing.join('، ')}',
        ),
      SponsoredItem() => const _CardShell(
          color: Color(0xFFE9E4D8),
          badge: 'إعلان',
          corner: 'برعاية',
          title: 'وصفة من [اسم المعلن]',
          meta: 'إعلان أصلي من AdMob بنفس شكل الكروت',
        ),
    };
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.color,
    required this.badge,
    required this.corner,
    required this.title,
    required this.meta,
    this.badgeIcon,
    this.dish,
  });

  final Color color;
  final String badge;
  final IconData? badgeIcon;
  final String corner;
  final String title;
  final String meta;
  final Dish? dish;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        color: color,
        // Light from the top, like the design.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.08)!, color],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, 16),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: GlassPill(text: badge, icon: badgeIcon)),
              const SizedBox(width: 8),
              Flexible(child: GlassPill(text: corner)),
            ],
          ),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, c) {
                  // Never bigger than the space left (long titles take more room).
                  final size =
                      (c.biggest.shortestSide * 0.95).clamp(0, 300).toDouble();
                  return dish == null
                      ? Icon(Icons.campaign_outlined,
                          size: size * 0.4, color: const Color(0x55000000))
                      : DishCardImage(dish: dish!, size: size);
                },
              ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0x26FFFFFF)),
                  gradient: const LinearGradient(
                    begin: AlignmentDirectional.topEnd,
                    end: AlignmentDirectional.bottomStart,
                    colors: [Color(0xB34A3A3A), Color(0xE616161A)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFFC4C4CA),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDeck extends StatelessWidget {
  const _EmptyDeck({required this.onRestart, required this.onAskAi});

  final VoidCallback onRestart;
  final VoidCallback onAskAi;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.restaurant_menu_rounded, size: 48, color: p.muted),
        const SizedBox(height: 12),
        Text('خلصت الاقتراحات',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: 6),
        const SectionLabel('زوّد مكونات أو غيّر المود عشان تطلع أكلات تانية'),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onAskAi,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('اسأل المساعد الذكي'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.lime,
            foregroundColor: AppColors.ink,
            minimumSize: const Size(220, 52),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: onRestart,
          style: OutlinedButton.styleFrom(
            foregroundColor: p.text,
            side: BorderSide(color: p.borderStrong),
            shape: const StadiumBorder(),
          ),
          child: const Text('رجّعني لأول كارت'),
        ),
      ],
    );
  }
}
