import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../data/categories.dart';
import '../../data/dish_search.dart';
import '../../data/meal_ingredients.dart';
import '../../models/dish.dart';
import '../../services/api_client.dart';
import '../../services/ingredient_recognizer.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../state/trending_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/ask_ai.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';
import '../../widgets/trending_meta.dart';

/// Home: greeting, food-photo banner, meal type, ingredients (search or
/// voice, groups, picked), mood, and today's trending dishes.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final IngredientRecognizer _recognizer = SpeechIngredientRecognizer();
  final _search = TextEditingController();
  String _query = '';
  String? _transcript;
  bool _listening = false;

  @override
  void dispose() {
    _recognizer.stop();
    _search.dispose();
    super.dispose();
  }

  /// Mic: tap to start, tap again to stop. It keeps listening through pauses
  /// until the user taps stop; ingredients are added live as they are heard.
  Future<void> _listen() async {
    if (_listening) {
      await _recognizer.stop();
      return;
    }
    setState(() {
      _listening = true;
      _transcript = null;
    });
    final synonyms = ref.read(catalogProvider).synonyms;
    final kitchen = ref.read(kitchenProvider.notifier);
    try {
      final text = await _recognizer.listen(
        onPartial: (t) {
          if (!mounted) return;
          setState(() => _transcript = t);
          // Show each ingredient as soon as it's said.
          kitchen.addAll(parseIngredients(t, synonyms));
        },
      );
      final found = parseIngredients(text, synonyms);
      kitchen.addAll(found);
      if (!mounted) return;
      setState(() => _transcript = text.trim().isEmpty ? null : text);
      if (text.trim().isNotEmpty && found.isEmpty) {
        showSoon(context, 'مالقيتش مكونات أعرفها في الكلام ده. جرّب تاني أو اختار بنفسك.');
      }
    } on RecognizerException catch (e) {
      if (mounted) showSoon(context, e.message);
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  void _openCategory(IngredientCategory category) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _CategorySheet(category: category, meal: ref.read(kitchenProvider).meal),
    );
  }

  /// Appetizers and sweets: show the six general groups too ("مكونات تانية").
  bool _allGroups = false;

  @override
  Widget build(BuildContext context) {
    final kitchen = ref.watch(kitchenProvider);
    final special = MealIngredients.of(kitchen.meal);
    final notifier = ref.read(kitchenProvider.notifier);
    final suggestions = ref.watch(suggestionsProvider);
    final catalog = ref.watch(catalogProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Header(),
                    const SizedBox(height: 16),
                    _HeroBanner(meal: kitchen.meal),
                    const SizedBox(height: 16),
                    _AllDishesCard(dishes: catalog.dishes),
                    const SizedBox(height: 16),
                    // نوع الوجبة
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeader(icon: Icons.restaurant_rounded, title: 'نوع الوجبة', size: 17),
                          const SizedBox(height: 12),
                          MealPicker(selected: kitchen.meal, onChanged: notifier.setMeal),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // اختار مكوناتك: search or voice, the groups, and what's picked.
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionHeader(
                            icon: Icons.tune_rounded,
                            title: 'اختار مكوناتك',
                            size: 17,
                            trailing: _ModeToggle(mode: kitchen.mode, onChanged: notifier.setMode),
                          ),
                          const SizedBox(height: 12),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: switch (kitchen.mode) {
                              InputMode.pick => _SearchBox(
                                  key: const ValueKey('pick'),
                                  controller: _search,
                                  query: _query,
                                  catalog: catalog,
                                  selected: kitchen.selected,
                                  onQuery: (q) => setState(() => _query = q.trim()),
                                  onToggle: notifier.toggle,
                                ),
                              InputMode.voice => _VoiceCard(
                                  key: const ValueKey('voice'),
                                  catalog: catalog,
                                  transcript: _transcript,
                                  listening: _listening,
                                  selected: kitchen.selected,
                                  onListen: _listen,
                                  onToggle: notifier.toggle,
                                ),
                              InputMode.photo => const _PhotoCard(key: ValueKey('photo')),
                            },
                          ),
                          const SizedBox(height: 14),
                          if (special != null)
                            _FeaturedIngredients(
                              names: special.featured.where(catalog.chips.contains).toList(),
                              catalog: catalog,
                              selected: kitchen.selected,
                              onToggle: notifier.toggle,
                            )
                          else
                            _CategoryGrid(selected: kitchen.selected, catalog: catalog, onOpen: _openCategory),
                          if (kitchen.selected.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _SelectedChips(
                              selected: kitchen.selected,
                              emoji: catalog.emoji,
                              images: catalog.images,
                              onRemove: notifier.toggle,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (special != null) ...[
                      const SizedBox(height: 16),
                      _SuitableGroups(
                        special: special,
                        meal: kitchen.meal,
                        catalog: catalog,
                        selected: kitchen.selected,
                        expanded: _allGroups,
                        onOpen: _openCategory,
                        onMore: () => setState(() => _allGroups = !_allGroups),
                      ),
                    ],
                    const SizedBox(height: 16),
                    // المود النهارده
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeader(icon: Icons.mood_rounded, title: 'المود النهارده', size: 17),
                          const SizedBox(height: 12),
                          // Two rows of two: four pills in one row cut the labels on small phones.
                          for (var r = 0; r < Mood.values.length; r += 2) ...[
                            if (r > 0) const SizedBox(height: 8),
                            Row(
                              children: [
                                for (final mood in Mood.values.skip(r).take(2)) ...[
                                  if (mood != Mood.values[r]) const SizedBox(width: 8),
                                  Expanded(
                                    child: SelectPill(
                                      label: mood.label,
                                      icon: mood.icon,
                                      height: 46,
                                      selected: kitchen.mood == mood,
                                      onTap: () => notifier.setMood(mood),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const _TrendingToday(),
                  ],
                ),
              ),
            ),
            _BottomActions(meal: kitchen.meal, picked: kitchen.selected.length, matches: suggestions.length),
          ],
        ),
      ),
    );
  }
}

/// "كل الأكلات": opens every dish we have, to browse and pick from.
class _AllDishesCard extends StatelessWidget {
  const _AllDishesCard({required this.dishes});

  final List<Dish> dishes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: p.shadow),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: p.border)),
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push('/dishes'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                for (final d in dishes.where((d) => d.heroImage != null || d.cardImage != null).take(2)) ...[
                  DishThumb(dish: d, size: 48),
                  const SizedBox(width: 8),
                ],
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('كل الأكلات',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                      Text('اتفرّج على ${arNum(dishes.length)} أكلة واختار',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: p.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.subtle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "الأكتر طبخاً النهارده": dishes most people cooked today, in a row you
/// swipe sideways. Hidden while loading, offline, or when nobody cooked yet.
class _TrendingToday extends ConsumerWidget {
  const _TrendingToday();

  /// Cards on the home screen; the rest are behind "المزيد".
  static const _homeCount = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final items = ref.watch(trendingTodayProvider).value ?? const <TrendingDish>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        SectionHeader(
          icon: Icons.local_fire_department_rounded,
          title: 'الأكتر طبخاً النهارده',
          // The whole list (up to 30 dishes) on its own page.
          trailing: TextButton(
            onPressed: () => context.push('/trending'),
            style: TextButton.styleFrom(foregroundColor: p.muted),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('عرض الكل', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                Icon(Icons.chevron_left_rounded, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // Let the cards reach the screen edges while lining up with the page.
            clipBehavior: Clip.none,
            itemCount: items.length.clamp(0, _homeCount),
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => _TrendingCard(item: items[i], rank: i + 1),
          ),
        ),
      ],
    );
  }
}

class _TrendingCard extends StatelessWidget {
  const _TrendingCard({required this.item, required this.rank});

  final TrendingDish item;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final dish = item.dish;
    final radius = BorderRadius.circular(20);
    final cooks = cooksLabel(item.cooks);
    // Photo card like the suggestions: picture behind, details on a dark fade.
    return Semantics(
      button: true,
      label: '${dish.name}، $cooks النهارده',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => context.push('/recipe/${dish.id}'),
        child: Container(
          width: 150,
          decoration: BoxDecoration(borderRadius: radius, boxShadow: context.palette.shadow),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DishPhoto(dish: dish, platePosition: const Alignment(0, -0.55)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.35, 1],
                      colors: [Color(0x00000000), Color(0xE60B0D14)],
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: rank == 1 ? AppColors.lime : const Color(0x8C0F1320),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(arNum(rank),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: rank == 1 ? AppColors.ink : AppColors.white,
                        )),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.white)),
                      const SizedBox(height: 4),
                      TrendingMeta(cooks: item.cooks, minutes: dish.minutes, onPhoto: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The actions under Home, in ONE row so they take little height:
/// the main button (wide) + one small second choice (icon over a short word).
/// - nothing picked: "اقترحلي أكلة" + "منيو كامل";
/// - picked, with matching dishes: "وريني الأكلات (n)" + "أفكار AI";
/// - picked, no match: "اقترحلي بالمكونات دي" + "منيو كامل".
/// A full menu is a meal, so appetizers and sweets don't offer it.
class _BottomActions extends StatelessWidget {
  const _BottomActions({required this.meal, required this.picked, required this.matches});

  final Meal meal;
  final int picked;
  final int matches;

  @override
  Widget build(BuildContext context) {
    const combo = _SmallAction(
      icon: Icons.restaurant_menu_rounded,
      label: 'منيو كامل',
      semantics: 'منيو كامل: شوربة وطبق رئيسي وطبق جانبي بالذكاء الاصطناعي',
      route: '/ai?combo=1',
    );

    final (Widget primary, Widget secondary) = switch ((picked, matches)) {
      (0, _) => (
          PrimaryCta(
            compact: true,
            label: 'اقترحلي أكلة',
            icon: Icons.auto_awesome,
            onTap: () => context.push('/ai?open=1'),
          ),
          combo,
        ),
      (_, > 0) => (
          PrimaryCta(
            compact: true,
            label: 'وريني الأكلات',
            badge: arNum(matches),
            icon: Icons.restaurant_rounded,
            onTap: () => context.push('/suggestions'),
          ),
          const _SmallAction(
            icon: Icons.auto_awesome,
            label: 'أفكار AI',
            semantics: 'أكلات تانية بالذكاء الاصطناعي بالمكونات اللي اخترتها',
            route: '/ai',
          ),
        ),
      _ => (
          PrimaryCta(
            compact: true,
            label: 'اقترحلي بالمكونات دي',
            icon: Icons.auto_awesome,
            onTap: () => context.push('/ai'),
          ),
          combo,
        ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: [
          Expanded(child: primary),
          if (secondary != combo || meal.isMainMeal) ...[
            const SizedBox(width: 10),
            secondary,
          ],
        ],
      ),
    );
  }
}

/// The small second choice next to the main button: icon over a short word.
class _SmallAction extends StatelessWidget {
  const _SmallAction({
    required this.icon,
    required this.label,
    required this.semantics,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String semantics;
  final String route;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(18);
    // Deep green in light mode, surface in dark (like the mockup).
    final bg = p.isDark ? p.surface : const Color(0xFF173B2C);
    final fg = p.isDark ? p.text : AppColors.white;
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: p.isDark ? BorderSide(color: p.border) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push(route),
          child: SizedBox(
            width: 92,
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: p.isDark ? p.accent : AppColors.lime),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      maxLines: 1,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scene

/// "أهلاً بيك 👋" with the menu and theme buttons.
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('أهلاً بيك 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.3, color: p.text)),
              const SizedBox(height: 2),
              Text('جاهز تختار وجبتك النهارده؟',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: p.muted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // "منيو النهارده" with how many dishes it has.
        _MenuButton(count: ref.watch(menuProvider).dishes.length),
        const SizedBox(width: 8),
        _RoundButton(
          icon: p.isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
          tooltip: p.isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
          onTap: () => ref.read(themeModeProvider.notifier).toggle(brightness),
        ),
      ],
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _RoundButton(
          icon: Icons.restaurant_menu_rounded,
          tooltip: count == 0 ? 'منيو النهارده' : 'منيو النهارده: ${arNum(count)}',
          onTap: () => context.push('/menu'),
        ),
        if (count > 0)
          PositionedDirectional(
            top: -4,
            end: -4,
            child: IgnorePointer(
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.accent2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.bg, width: 1.5),
                ),
                child: Text(arNum(count),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.white)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Header button: a 46px circle, surface color, soft border.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: p.shadow),
        child: Material(
          color: p.surface,
          shape: CircleBorder(side: BorderSide(color: p.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 46, height: 46, child: Icon(icon, color: p.text, size: 22)),
          ),
        ),
      ),
    );
  }
}

/// Food photo with "اكتشف وجبتك" and "تتغدى إيه النهارده؟" on a dark fade.
class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.meal});

  final Meal meal;

  String get _ask => switch (meal) {
        Meal.breakfast => 'تفطر إيه',
        Meal.lunch => 'تتغدى إيه',
        Meal.dinner => 'تتعشى إيه',
        Meal.appetizer => 'تفتح نفسك بإيه',
        Meal.dessert => 'تحلّي بإيه',
      };

  String get _photo => switch (meal) {
        Meal.breakfast => 'assets/images/hero_breakfast.jpg',
        Meal.lunch => 'assets/images/hero_lunch.jpg',
        Meal.dinner => 'assets/images/hero_dinner.jpg',
        Meal.appetizer => 'assets/images/hero_appetizer.jpg',
        Meal.dessert => 'assets/images/hero_dessert.jpg',
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(26);
    return Container(
      height: 230,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: p.isDark ? null : const [BoxShadow(color: Color(0x26172033), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Each meal has its own photo; a soft cross-fade when it changes.
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Image.asset(
                _photo,
                key: ValueKey(_photo),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.3, 0.62, 1],
                  colors: [Color(0x00000000), Color(0x660B0E17), Color(0xE60B0E17)],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xB3163A28),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppColors.lime.withValues(alpha: 0.55)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_awesome, size: 15, color: AppColors.lime),
                        SizedBox(width: 6),
                        Text('اكتشف وجبتك',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.lime)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('$_ask النهارده؟',
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w700, height: 1.25, color: AppColors.white)),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'اختار مكوناتك وسيب علينا اقتراح الوجبة المناسبة.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, height: 1.5, color: AppColors.onPhotoMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Input

/// Shows "صورة" (pick ingredients from a photo) in the input switch.
const kPhotoInputEnabled = false;

/// Type or talk: small icon segments next to "اختار مكوناتك".
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final InputMode mode;
  final ValueChanged<InputMode> onChanged;

  static const _labels = {
    InputMode.pick: 'اكتب أو اختار',
    InputMode.voice: 'قول بالصوت',
    InputMode.photo: 'صورة',
  };

  static const _icons = {
    InputMode.pick: Icons.keyboard_alt_outlined,
    InputMode.voice: Icons.mic_none_rounded,
    InputMode.photo: Icons.photo_camera_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The photo option is hidden for now (set kPhotoInputEnabled to bring it back).
    final modes = [
      for (final m in InputMode.values)
        if (m != InputMode.photo || kPhotoInputEnabled) m
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in modes)
            Tooltip(
              message: _labels[m]!,
              child: Semantics(
                button: true,
                selected: m == mode,
                label: _labels[m],
                child: GestureDetector(
                  onTap: () => onChanged(m),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 44,
                    height: 36,
                    decoration: BoxDecoration(
                      color: m == mode ? p.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(_icons[m], size: 20, color: m == mode ? AppColors.ink : p.muted),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Search field. While typing, matching ingredients appear right under it.
class _SearchBox extends StatelessWidget {
  const _SearchBox({
    super.key,
    required this.controller,
    required this.query,
    required this.catalog,
    required this.selected,
    required this.onQuery,
    required this.onToggle,
  });

  final TextEditingController controller;
  final String query;
  final Catalog catalog;
  final Set<String> selected;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Match the name or any other word for it (دجاج -> فراخ), ignoring
    // spelling differences (جبنه = جبنة, ارز = أرز) and a leading "ال".
    final viaSynonym = {
      for (final e in catalog.synonyms.entries)
        if (query.isNotEmpty && arMatches(e.key, query)) e.value
    };
    final matches = query.isEmpty
        ? const <String>[]
        : catalog.chips.where((i) => arMatches(i, query) || viaSynonym.contains(i)).toList();
    // Dishes by name ("كشري") or by what they're cooked with ("فراخ"), best first.
    final found = query.isEmpty ? const <Dish>[] : searchDishes(catalog.dishes, query, catalog);
    final dishes = found.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          onChanged: onQuery,
          style: TextStyle(fontSize: 15, color: p.text),
          decoration: InputDecoration(
            hintText: 'دوّر على مكون أو أكلة…',
            prefixIcon: Icon(Icons.search_rounded, color: p.muted, size: 22),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'امسح',
                    icon: Icon(Icons.close_rounded, color: p.muted),
                    onPressed: () {
                      controller.clear();
                      onQuery('');
                    },
                  ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: p.accent2, width: 1.5)),
          ),
        ),
        if (query.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (matches.isEmpty && dishes.isEmpty)
            AskAiForDish(query: query, message: 'مفيش مكون ولا أكلة بالاسم ده عندنا')
          else if (matches.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in matches)
                  SelectPill(
                    label: i,
                    leading: catalog.emoji[i],
                    leadingImage: catalog.images[i],
                    selected: selected.contains(i),
                    onTap: () => onToggle(i),
                  ),
              ],
            ),
          if (dishes.isNotEmpty) ...[
            const SizedBox(height: 14),
            const SectionLabel('أكلات مناسبة'),
            const SizedBox(height: 8),
            for (final d in dishes) _DishResult(dish: d),
            if (found.length > dishes.length)
              TextButton.icon(
                icon: const Icon(Icons.grid_view_rounded),
                label: Text('شوف كل النتايج (${arNum(found.length)})'),
                onPressed: () => context.push('/dishes?q=${Uri.encodeQueryComponent(query.trim())}'),
              ),
          ],
        ],
      ],
    );
  }
}

/// A dish found by name in the search box: opens its recipe.
class _DishResult extends StatelessWidget {
  const _DishResult({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/recipe/${dish.id}'),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                DishThumb(dish: dish, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      Text('${arNum(dish.minutes)} دقيقة · ${arNum(dish.ingredients.length)} مكونات',
                          style: TextStyle(fontSize: 13, color: p.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: p.faint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What's picked so far, as removable lime chips.
class _SelectedChips extends StatelessWidget {
  const _SelectedChips({required this.selected, required this.emoji, required this.images, required this.onRemove});

  final Set<String> selected;
  final Map<String, String> emoji;
  final Map<String, String> images;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          count == 1 ? 'اخترت مكون واحد' : 'اخترت ${arNum(count)} مكونات',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in selected)
              _SelectedChip(label: i, emoji: emoji[i], image: images[i], onRemove: () => onRemove(i)),
          ],
        ),
      ],
    );
  }
}

class _SelectedChip extends StatelessWidget {
  const _SelectedChip({required this.label, required this.emoji, required this.onRemove, this.image});

  final String label;
  final String? emoji;
  final String? image;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 40,
      padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
      decoration: BoxDecoration(
        color: p.accent,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink)),
          if (image != null) ...[
            const SizedBox(width: 8),
            ClipOval(
              child: AppImage(
                path: image,
                width: 26,
                height: 26,
                fallback: emoji == null
                    ? const SizedBox(width: 26, height: 26)
                    : Center(child: Text(emoji!, style: const TextStyle(fontSize: 18))),
              ),
            ),
          ] else if (emoji != null) ...[
            const SizedBox(width: 8),
            Text(emoji!, style: const TextStyle(fontSize: 18)),
          ],
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: 'شيل $label',
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                child: Icon(Icons.close_rounded, size: 16, color: p.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Categories

/// A group's picture: the photo uploaded from the admin, else the built-in
/// picture, else its emojis.
class _CategoryPicture extends ConsumerWidget {
  const _CategoryPicture({required this.category, required this.emojiSize});

  final IngredientCategory category;
  final double emojiSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final builtIn = category.image != null
        ? Image.asset(category.image!, fit: BoxFit.contain)
        : Center(child: FittedBox(child: Text(category.emojis, style: TextStyle(fontSize: emojiSize))));
    final uploaded = ref.watch(catalogProvider.select((c) => c.categoryImages[category]));
    if (uploaded == null) return builtIn;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AppImage(path: uploaded, fit: BoxFit.cover, fallback: builtIn),
    );
  }
}

/// The six general groups:
/// بروتين - نشويات - بقوليات / فاكهة وخضار - ألبان وجبن - توابل وصلصات
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.selected, required this.catalog, required this.onOpen});

  final Set<String> selected;
  final Catalog catalog;
  final ValueChanged<IngredientCategory> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in const [
          [IngredientCategory.protein, IngredientCategory.starches, IngredientCategory.legumes],
          [IngredientCategory.vegetables, IngredientCategory.dairy, IngredientCategory.spices],
        ]) ...[
          if (row.first != IngredientCategory.protein) const SizedBox(height: 10),
          Row(
            children: [
              for (final c in row) ...[
                if (c != row.first) const SizedBox(width: 10),
                Expanded(
                  child: _CategoryTile(
                    category: c,
                    count: selected.where((i) => catalog.groupOf(i) == c).length,
                    onTap: () => onOpen(c),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Appetizers and sweets: the ingredients they're made of, as photo tiles in a
/// row you swipe sideways. Tap to pick.
class _FeaturedIngredients extends StatelessWidget {
  const _FeaturedIngredients({
    required this.names,
    required this.catalog,
    required this.selected,
    required this.onToggle,
  });

  final List<String> names;
  final Catalog catalog;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 104,
      child: ListView.separated(
        // Another meal starts from its first ingredient.
        key: ValueKey(names.firstOrNull),
        scrollDirection: Axis.horizontal,
        itemCount: names.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => _IngredientTile(
          name: names[i],
          emoji: catalog.emoji[names[i]],
          image: catalog.images[names[i]],
          selected: selected.contains(names[i]),
          onTap: () => onToggle(names[i]),
        ),
      ),
    );
  }
}

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({
    required this.name,
    required this.emoji,
    required this.image,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String? emoji;
  final String? image;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plain = Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 34),
      child: FittedBox(child: Text(emoji ?? '🍽️', style: const TextStyle(fontSize: 38))),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: Material(
        color: p.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? p.accent : p.border, width: selected ? 2.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 74,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (image == null)
                  plain
                else ...[
                  AppImage(path: image, fit: BoxFit.cover, fallback: plain),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xD90B0E17)],
                      ),
                    ),
                  ),
                ],
                Positioned(
                  left: 4,
                  right: 4,
                  bottom: 8,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(name,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: image == null ? p.text : AppColors.white)),
                  ),
                ),
                if (selected)
                  const PositionedDirectional(
                    top: 6,
                    end: 6,
                    child: CircleAvatar(
                      radius: 12,
                      backgroundColor: AppColors.green,
                      child: Icon(Icons.check_rounded, size: 17, color: AppColors.white),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "مكونات مناسبة للحلويات": the groups that suit this kind of dish with two
/// examples each, and "مكونات تانية" for all six groups. Cream in both themes.
class _SuitableGroups extends StatelessWidget {
  const _SuitableGroups({
    required this.special,
    required this.meal,
    required this.catalog,
    required this.selected,
    required this.expanded,
    required this.onOpen,
    required this.onMore,
  });

  static const _cream = Color(0xFFFDEBD3);
  static const _creamMuted = Color(0xFF5C5348);

  final MealIngredients special;
  final Meal meal;
  final Catalog catalog;
  final Set<String> selected;
  final bool expanded;
  final ValueChanged<IngredientCategory> onOpen;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final used = {...special.featured.where(catalog.chips.contains), ...ingredientsOf(catalog, meal)};

    Widget tile({
      required Color color,
      required Widget picture,
      required String title,
      required String note,
      required VoidCallback onTap,
      int count = 0,
    }) =>
        Expanded(
          child: Semantics(
            button: true,
            label: count > 0 ? '$title: ${arNum(count)}' : '$title $note',
            excludeSemantics: true,
            child: Material(
              color: color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: count > 0 ? AppColors.green : Colors.transparent, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 122,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                        child: Column(
                          children: [
                            SizedBox(height: 40, child: Center(child: picture)),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(title,
                                  maxLines: 1,
                                  style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink)),
                            ),
                            Expanded(
                              child: Text(note,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, height: 1.35, color: _creamMuted)),
                            ),
                          ],
                        ),
                      ),
                      if (count > 0)
                        PositionedDirectional(
                          top: 5,
                          end: 5,
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: AppColors.green,
                            child: Text(arNum(count),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.white)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

    const tints = [Color(0xFFFAD9A8), Color(0xFFFBD3B5), Color(0xFFEADCEB)];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _cream, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('💡', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(special.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
                    Text(special.subtitle, style: const TextStyle(fontSize: 13, color: _creamMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (n, c) in special.groups.indexed) ...[
                tile(
                  color: tints[n],
                  picture: FittedBox(child: Text(_groupEmoji(c), style: const TextStyle(fontSize: 32))),
                  title: c.label,
                  note: used.where((i) => catalog.groupOf(i) == c).take(2).join(' - '),
                  count: selected.where((i) => catalog.groupOf(i) == c).length,
                  onTap: () => onOpen(c),
                ),
                const SizedBox(width: 8),
              ],
              tile(
                color: const Color(0xFFEDE3DC),
                picture: CircleAvatar(
                  radius: 17,
                  backgroundColor: const Color(0xFF7D7A80),
                  child: Icon(expanded ? Icons.remove_rounded : Icons.add_rounded, color: AppColors.white),
                ),
                title: expanded ? 'أقل' : 'أكتر',
                note: 'كل المكونات',
                onTap: onMore,
              ),
            ],
          ),
          if (expanded) ...[
            const SizedBox(height: 12),
            _CategoryGrid(selected: selected, catalog: catalog, onOpen: onOpen),
          ],
        ],
      ),
    );
  }

  String _groupEmoji(IngredientCategory c) => switch ((meal, c)) {
        (Meal.dessert, IngredientCategory.starches) => '🌾',
        (Meal.dessert, IngredientCategory.protein) => '🥚',
        (Meal.dessert, IngredientCategory.dairy) => '🧈',
        (_, IngredientCategory.dairy) => '🥛',
        (_, IngredientCategory.vegetables) => '🥗',
        (_, IngredientCategory.legumes) => '🫘',
        _ => c.emojis,
      };
}

/// A group as a photo tile: the uploaded photo (or built-in picture) with
/// its name at the bottom; a green count badge when something is picked.
class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category, required this.count, required this.onTap});

  final IngredientCategory category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final radius = BorderRadius.circular(18);
    final uploaded = ref.watch(catalogProvider.select((c) => c.categoryImages[category]));
    // Built-in pictures fill the tile like photos; emojis only when there's none.
    final builtIn = category.image != null
        ? Image.asset(category.image!, fit: BoxFit.cover)
        : Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 34),
            child: Center(child: FittedBox(child: Text(category.emojis, style: const TextStyle(fontSize: 36)))),
          );
    final photo = uploaded != null || category.image != null;
    return Semantics(
      button: true,
      label: count > 0 ? '${category.label}: ${arNum(count)}' : category.label,
      excludeSemantics: true,
      child: Material(
        color: p.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: count > 0 ? p.accent2 : p.border, width: count > 0 ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (uploaded != null)
                  AppImage(path: uploaded, fit: BoxFit.cover, fallback: builtIn)
                else
                  builtIn,
                if (photo)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xD90B0E17)],
                      ),
                    ),
                  ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 8,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      category.label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: photo ? AppColors.white : p.text,
                      ),
                    ),
                  ),
                ),
                if (count > 0)
                  PositionedDirectional(
                    top: 6,
                    end: 6,
                    child: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.accent2, shape: BoxShape.circle),
                      child: Text(
                        arNum(count),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with the ingredients of one group, tap to add/remove.
/// Has its own search (same spelling-tolerant matching as the Home search).
class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({required this.category, required this.meal});

  final IngredientCategory category;

  /// Appetizers and sweets: what they use comes first.
  final Meal meal;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final p = context.palette;
    final catalog = ref.watch(catalogProvider);
    final selected = ref.watch(kitchenProvider).selected;
    var all = catalog.chips.where((i) => catalog.groupOf(i) == category).toList();
    if (MealIngredients.of(widget.meal) != null) {
      final first = ingredientsOf(catalog, widget.meal).where(all.contains).toList();
      all = [...first, ...all.where((i) => !first.contains(i))];
    }
    // Other names count too (حليب -> لبن).
    final viaSynonym = {
      for (final e in catalog.synonyms.entries)
        if (_query.isNotEmpty && arMatches(e.key, _query)) e.value
    };
    final items = _query.isEmpty
        ? all
        : all.where((i) => arMatches(i, _query) || viaSynonym.contains(i)).toList();

    return SafeArea(
      child: Padding(
        // Stay above the keyboard while typing.
        padding: EdgeInsets.fromLTRB(22, 0, 22, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 56,
                  height: 46,
                  child: _CategoryPicture(category: category, emojiSize: 26),
                ),
                const SizedBox(width: 10),
                Text(category.title,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _search,
              onChanged: (q) => setState(() => _query = q.trim()),
              style: TextStyle(fontSize: 16, color: p.text),
              decoration: InputDecoration(
                hintText: 'دوّر في ${category.title}…',
                prefixIcon: Icon(Icons.search_rounded, color: p.muted),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'امسح',
                        icon: Icon(Icons.close_rounded, color: p.muted),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Text(_query.isEmpty ? 'مفيش مكونات هنا لسه' : 'مفيش مكون بالاسم ده هنا',
                  style: TextStyle(color: p.muted))
            else
              // Long groups (توابل: 20+) scroll inside the sheet.
              ConstrainedBox(
                // Shorter while the keyboard is open, so nothing overflows.
                constraints: BoxConstraints(
                  maxHeight: ((MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom) * 0.4)
                      .clamp(110.0, 520.0),
                ),
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final i in items)
                        SelectPill(
                          label: i,
                          leading: catalog.emoji[i],
                          leadingImage: catalog.images[i],
                          height: 48,
                          selected: selected.contains(i),
                          onTap: () => ref.read(kitchenProvider.notifier).toggle(i),
                        ),
                    ],
                  ),
                ),
              ),
            if (category == IngredientCategory.spices && catalog.staples.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${catalog.staples.join('، ')} بنفترض إنها موجودة في كل بيت، ومش محتاج تختارها.',
                      style: TextStyle(fontSize: 14, height: 1.5, color: p.muted),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Holds the voice/photo input inside "اختار مكوناتك" (the card is around it).
class _InputCard extends StatelessWidget {
  const _InputCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(18)),
      child: child,
    );
  }
}

class _VoiceCard extends StatelessWidget {
  const _VoiceCard({
    super.key,
    required this.catalog,
    required this.transcript,
    required this.listening,
    required this.selected,
    required this.onListen,
    required this.onToggle,
  });

  final Catalog catalog;
  final String? transcript;
  final bool listening;
  final Set<String> selected;
  final VoidCallback onListen;
  final ValueChanged<String> onToggle;

  static const _bars = [10.0, 22.0, 14.0, 28.0, 16.0, 8.0, 18.0];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final heard = transcript == null
        ? <String>{}
        : parseIngredients(transcript!, catalog.synonyms);

    return _InputCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final h in _bars)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsetsDirectional.only(end: 3),
                  width: 3,
                  height: listening ? h : 6,
                  decoration: BoxDecoration(
                    color: p.limeText,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: SectionLabel(listening ? 'بسمعك… اضغط تاني لما تخلص' : 'المساعد الصوتي'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            transcript == null
                ? 'اضغط على المايك وقول اللي عندك، مثلًا: "عندي فراخ ورز وطماطم"'
                : '"$transcript"',
            style: TextStyle(
              fontSize: transcript == null ? 15 : 19,
              height: 1.5,
              color: transcript == null ? p.muted : p.text,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in heard)
                SelectPill(
                  label: i,
                  leading: catalog.emoji[i],
                  leadingImage: catalog.images[i],
                  height: 40,
                  selected: selected.contains(i),
                  onTap: () => onToggle(i),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Center(
            child: Semantics(
              button: true,
              label: listening ? 'وقّف' : 'اتكلم',
              child: GestureDetector(
                onTap: onListen,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: listening ? AppColors.skip : p.accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (listening ? AppColors.skip : p.accent).withValues(alpha: 0.4),
                        blurRadius: 24,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  // Stop button while listening (tap to finish early).
                  child: Icon(listening ? Icons.stop_rounded : Icons.mic_none_rounded,
                      color: listening ? AppColors.white : AppColors.ink, size: listening ? 34 : 30),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _InputCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 210,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.borderStrong, width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.center_focus_weak_rounded,
                    color: p.limeText, size: 42),
                const SizedBox(height: 10),
                Text('صوّر التلاجة أو الرف',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.text)),
                const SizedBox(height: 6),
                Text(
                  'وهنتعرّف على المكونات لوحدنا، وتقدر تعدّلها بعدين',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.muted, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              textStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            // TODO: image_picker -> compress to ~1024px -> backend /recognize
            onPressed: () =>
                showSoon(context, 'التصوير هيتفعّل في الخطوة الجاية'),
            icon: const Icon(Icons.photo_camera_rounded),
            label: const Text('افتح الكاميرا'),
          ),
        ],
      ),
    );
  }
}
