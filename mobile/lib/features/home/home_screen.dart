import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../data/categories.dart';
import '../../models/dish.dart';
import '../../services/api_client.dart';
import '../../services/ingredient_recognizer.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../state/trending_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';
import '../../widgets/trending_meta.dart';

/// Home: "نتعشى إيه النهارده؟" — warm kitchen scene, meal, how to add
/// ingredients, the chosen ingredients, and ingredient groups.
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
      builder: (_) => _CategorySheet(category: category),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kitchen = ref.watch(kitchenProvider);
    final notifier = ref.read(kitchenProvider.notifier);
    final suggestions = ref.watch(suggestionsProvider);
    final catalog = ref.watch(catalogProvider);

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _KitchenBackground()),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TopScene(
                          meal: kitchen.meal,
                          onMeal: notifier.setMeal,
                        ),
                        const SizedBox(height: 18),
                        _ModeSwitch(mode: kitchen.mode, onChanged: notifier.setMode),
                        const SizedBox(height: 16),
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
                        const SizedBox(height: 16),
                        _SectionTitle(icon: Icons.grid_view_rounded, text: 'أقسام المكونات'),
                        const SizedBox(height: 12),
                        // بروتين - نشويات - بقوليات / فاكهة وخضار - ألبان وجبن - توابل وصلصات
                        for (final row in const [
                          [IngredientCategory.protein, IngredientCategory.starches, IngredientCategory.legumes],
                          [IngredientCategory.vegetables, IngredientCategory.dairy, IngredientCategory.spices],
                        ]) ...[
                          Row(
                            children: [
                              for (final c in row) ...[
                                Expanded(
                                  child: _CategoryTile(
                                    category: c,
                                    count: kitchen.selected.where((i) => catalog.groupOf(i) == c).length,
                                    onTap: () => _openCategory(c),
                                  ),
                                ),
                                if (c != row.last) const SizedBox(width: 10),
                              ],
                            ],
                          ),
                          if (row.first == IngredientCategory.protein) const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 18),
                        _SelectedCard(
                          selected: kitchen.selected,
                          emoji: catalog.emoji,
                          images: catalog.images,
                          onRemove: notifier.toggle,
                        ),
                        const SizedBox(height: 22),
                        _SectionTitle(icon: Icons.mood_rounded, text: 'المود النهارده'),
                        const SizedBox(height: 12),
                        // Two rows of two: four pills in one row cut the labels on small phones.
                        for (var r = 0; r < Mood.values.length; r += 2) ...[
                          if (r > 0) const SizedBox(height: 10),
                          Row(
                            children: [
                              for (final mood in Mood.values.skip(r).take(2)) ...[
                                if (mood != Mood.values[r]) const SizedBox(width: 10),
                                Expanded(
                                  child: SelectPill(
                                    label: mood.label,
                                    icon: mood.icon,
                                    tone: PillTone.contrast,
                                    height: 50,
                                    selected: kitchen.mood == mood,
                                    onTap: () => notifier.setMood(mood),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        const _TrendingToday(),
                      ],
                    ),
                  ),
                ),
                _BottomActions(picked: kitchen.selected.length, matches: suggestions.length),
              ],
            ),
          ),
        ],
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
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(
              child: _SectionTitle(icon: Icons.local_fire_department_rounded, text: 'الأكتر طبخاً النهارده'),
            ),
            // The whole list (up to 30 dishes) on its own page.
            TextButton(
              onPressed: () => context.push('/trending'),
              style: TextButton.styleFrom(foregroundColor: p.limeText),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('المزيد', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  Icon(Icons.chevron_left_rounded, size: 20),
                ],
              ),
            ),
          ],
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
    final p = context.palette;
    final dish = item.dish;
    final radius = BorderRadius.circular(22);
    final cooks = cooksLabel(item.cooks);
    return Semantics(
      button: true,
      label: '${dish.name}، $cooks النهارده',
      excludeSemantics: true,
      child: Material(
        color: p.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push('/recipe/${dish.id}'),
          child: Container(
            width: 150,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(child: DishCardImage(dish: dish, size: 96)),
                    PositionedDirectional(
                      top: -4,
                      start: -4,
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: rank == 1 ? AppColors.lime : p.surface2,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.border),
                        ),
                        child: Text(arNum(rank),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: rank == 1 ? AppColors.ink : p.text,
                            )),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(dish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 4),
                TrendingMeta(cooks: item.cooks, minutes: dish.minutes),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons under Home, at most two, each saying what happens:
/// - nothing picked: "اقترحلي أكلة" (AI, no ingredients needed) + "منيو كامل";
/// - picked, with matching dishes: "وريني الأكلات (n)" + "اقترح بالذكاء الاصطناعي";
/// - picked, no match: "اقترح بالمكونات دي" (AI) + "منيو كامل".
/// (A disabled "اختار مكوناتك الأول" button and two look-alike AI buttons confused people.)
class _BottomActions extends StatelessWidget {
  const _BottomActions({required this.picked, required this.matches});

  final int picked;
  final int matches;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Widget primary;
    final Widget secondary;
    String? hint;

    const combo = _SecondaryAction(
      icon: Icons.restaurant_menu_rounded,
      title: 'منيو كامل',
      subtitle: 'شوربة + طبق رئيسي + طبق جانبي',
      route: '/ai?combo=1',
    );

    if (picked == 0) {
      hint = 'أو اختار المكونات اللي عندك من فوق، ونقولك تطبخ إيه';
      primary = PrimaryCta(
        label: 'اقترحلي أكلة',
        icon: Icons.auto_awesome,
        onTap: () => context.push('/ai?open=1'),
      );
      secondary = combo;
    } else if (matches > 0) {
      primary = PrimaryCta(
        label: 'وريني الأكلات',
        badge: arNum(matches),
        icon: Icons.restaurant_rounded,
        onTap: () => context.push('/suggestions'),
      );
      secondary = const _SecondaryAction(
        icon: Icons.auto_awesome,
        title: 'أفكار جديدة بالذكاء الاصطناعي',
        subtitle: 'أكلات تانية بالمكونات اللي اخترتها',
        route: '/ai',
      );
    } else {
      primary = PrimaryCta(
        label: 'اقترحلي بالمكونات دي',
        icon: Icons.auto_awesome,
        onTap: () => context.push('/ai'),
      );
      secondary = combo;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hint != null) ...[
            Text(hint, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: p.muted)),
            const SizedBox(height: 8),
          ],
          primary,
          const SizedBox(height: 8),
          secondary,
        ],
      ),
    );
  }
}

/// A full-width second choice: icon, what it is, and one line saying what you get.
class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(20);
    return Semantics(
      button: true,
      label: '$title: $subtitle',
      excludeSemantics: true,
      child: Material(
        color: p.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push(route),
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: p.limeTint, shape: BoxShape.circle),
                  child: Icon(icon, size: 20, color: p.limeText),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: p.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, color: p.subtle),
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

/// Cream kitchen wall with soft green "plants" in the corners.
class _KitchenBackground extends StatelessWidget {
  const _KitchenBackground();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget blob(Alignment a, double size, Color c) => Align(
          alignment: a,
          child: IgnorePointer(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
              ),
            ),
          ),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: p.isDark
              ? const [Color(0xFF15140F), Color(0xFF0E0E0C)]
              : const [Color(0xFFFCF7EF), Color(0xFFF7EEE1), Color(0xFFF3E8D9)],
        ),
      ),
      child: Stack(
        children: [
          blob(const Alignment(1.25, -1.05), 300, p.backGlow),
          blob(const Alignment(-1.3, -0.9), 260, p.backGlow.withValues(alpha: 0.18)),
          blob(const Alignment(1.3, 1.1), 260, p.backGlow.withValues(alpha: 0.16)),
          blob(const Alignment(-1.3, 1.1), 240, p.backGlow.withValues(alpha: 0.16)),
        ],
      ),
    );
  }
}

/// Header, title, the chef-hat picture on a wooden counter, and the meal pills.
class _TopScene extends StatelessWidget {
  const _TopScene({required this.meal, required this.onMeal});

  final Meal meal;
  final ValueChanged<Meal> onMeal;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Wooden counter behind the meal pills.
        Positioned(
          left: -20,
          right: -20,
          bottom: -12,
          height: 118,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: p.isDark
                      ? const [Color(0x00000000), Color(0x553A2A1A), Color(0x443A2A1A), Color(0x00000000)]
                      : const [Color(0x00EFD9B6), Color(0xFFEFD7B0), Color(0xFFE4C291), Color(0x00F3E8D9)],
                  stops: const [0, 0.22, 0.75, 1],
                ),
              ),
            ),
          ),
        ),
        // Chef hat + tomatoes on the board (left edge of the screen).
        Positioned(
          left: -20,
          bottom: 52,
          width: 138,
          child: IgnorePointer(
            child: Opacity(
              opacity: p.isDark ? 0.85 : 1,
              child: Image.asset('assets/images/hero_chef.png', fit: BoxFit.contain),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Header(),
            const SizedBox(height: 30),
            Padding(
              // Leave room for the picture on the left.
              padding: const EdgeInsetsDirectional.only(end: 84),
              child: _Title(meal: meal),
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                for (final m in Meal.values) ...[
                  Expanded(
                    child: _MealPill(meal: m, selected: m == meal, onTap: () => onMeal(m)),
                  ),
                  if (m != Meal.values.last) const SizedBox(width: 10),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;

    return Row(
      children: [
        // Logo only (no title text).
        Semantics(
          label: 'نطبخ إيه النهارده؟',
          image: true,
          child: Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: p.isDark ? p.surface : const Color(0xF2FFFFFF),
              shape: BoxShape.circle,
              border: Border.all(color: p.border),
              boxShadow: p.isDark
                  ? null
                  : const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4))],
            ),
            child: ClipOval(
              child: Image.asset('assets/images/logo_chef.png', fit: BoxFit.cover),
            ),
          ),
        ),
        const Spacer(),
        // "منيو النهارده" with how many dishes it has.
        _MenuButton(count: ref.watch(menuProvider).dishes.length),
        const SizedBox(width: 10),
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
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.bg, width: 1.5),
                ),
                child: Text(arNum(count),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.white)),
              ),
            ),
          ),
      ],
    );
  }
}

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
      child: Material(
        color: p.isDark ? p.surface : const Color(0xFFF1E9DD),
        shape: CircleBorder(side: BorderSide(color: p.border)),
        elevation: p.isDark ? 0 : 2,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: p.text, size: 26)),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.meal});

  final Meal meal;

  String get _verb => switch (meal) {
        Meal.breakfast => 'نفطر',
        Meal.lunch => 'نتغدى',
        Meal.dinner => 'نتعشى',
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final green = p.isDark ? AppColors.lime : AppColors.green;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$_verb إيه '),
                    TextSpan(text: 'النهارده؟', style: TextStyle(color: green)),
                  ],
                ),
                style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, height: 1.25, color: p.text),
              ),
            ),
            // Little "spark" strokes at the start of the title.
            PositionedDirectional(
              start: -16,
              top: -14,
              child: CustomPaint(size: const Size(26, 22), painter: _SparkPainter(green)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            'قولّي عندك إيه، بالطريقة اللي تحبها.',
            maxLines: 1,
            style: TextStyle(fontSize: 18, color: p.subtle),
          ),
        ),
        const SizedBox(height: 4),
        CustomPaint(size: const Size(150, 10), painter: _SwooshPainter(green)),
      ],
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * 0.15, size.height * 0.95), Offset(size.width * 0.05, size.height * 0.35), paint);
    canvas.drawLine(Offset(size.width * 0.45, size.height * 0.85), Offset(size.width * 0.55, size.height * 0.1), paint);
    canvas.drawLine(Offset(size.width * 0.7, size.height * 0.95), Offset(size.width, size.height * 0.6), paint);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.color != color;
}

class _SwooshPainter extends CustomPainter {
  _SwooshPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.1, size.height * 0.75)
      ..quadraticBezierTo(size.width * 0.5, size.height * 0.05, size.width * 0.95, size.height * 0.5);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.color != color;
}

class _MealPill extends StatelessWidget {
  const _MealPill({required this.meal, required this.selected, required this.onTap});

  final Meal meal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = selected ? AppColors.green : (p.isDark ? p.surface : const Color(0xFFFBF5EC));
    final fg = selected ? Colors.white : p.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(32),
        elevation: selected ? 4 : 1.5,
        shadowColor: selected ? const Color(0x663F8A2A) : const Color(0x22000000),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: onTap,
          child: Container(
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: selected ? AppColors.greenDeep : p.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    meal.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: fg),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(meal.icon, color: fg, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Input

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final InputMode mode;
  final ValueChanged<InputMode> onChanged;

  static const _labels = {
    InputMode.pick: 'اختار بنفسي',
    InputMode.voice: 'الكلام',
    InputMode.photo: 'صورة',
  };

  static const _icons = {
    InputMode.pick: Icons.check_rounded,
    InputMode.voice: Icons.mic_rounded,
    InputMode.photo: Icons.photo_camera_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final modes = InputMode.values;
    final children = <Widget>[];

    for (var i = 0; i < modes.length; i++) {
      final m = modes[i];
      final selected = m == mode;
      children.add(
        Expanded(
          // The selected pill gets more room (its label + check circle are wider).
          flex: selected ? 14 : 10,
          child: Semantics(
            button: true,
            selected: selected,
            child: GestureDetector(
              onTap: () => onChanged(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? AppColors.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(29),
                  boxShadow: selected
                      ? const [BoxShadow(color: Color(0x33A9CF45), blurRadius: 12, offset: Offset(0, 3))]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected)
                      Container(
                        width: 26,
                        height: 26,
                        decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, size: 17, color: AppColors.lime),
                      )
                    else
                      Icon(_icons[m], size: 22, color: p.text),
                    const SizedBox(width: 6),
                    // Shrinks on narrow phones instead of cutting the word.
                    Flexible(
                      child: FittedBox(
                       fit: BoxFit.scaleDown,
                       child: Text(
                        _labels[m]!,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected ? AppColors.ink : p.text,
                        ),
                       ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      if (i < modes.length - 1 && m != mode && modes[i + 1] != mode) {
        children.add(Container(width: 1, height: 30, color: p.borderStrong));
      }
    }

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : const Color(0xFFF5EEE4),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : const [BoxShadow(color: Color(0x12000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Row(children: children),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          onChanged: onQuery,
          style: TextStyle(fontSize: 17, color: p.text),
          decoration: InputDecoration(
            hintText: 'دوّر على مكون… مثل الفراخ أو الطماطم',
            hintStyle: TextStyle(color: p.muted, fontSize: 16),
            prefixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
              child: Icon(Icons.search_rounded, color: p.text, size: 28),
            ),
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
            filled: true,
            fillColor: p.isDark ? p.surface : const Color(0xFFF5EEE4),
            contentPadding: const EdgeInsets.symmetric(vertical: 20),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(34),
              borderSide: BorderSide(color: p.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(34),
              borderSide: BorderSide(color: p.limeText, width: 1.5),
            ),
          ),
        ),
        if (query.isNotEmpty) ...[
          const SizedBox(height: 12),
          if (matches.isEmpty)
            const SectionLabel('مفيش مكون بالاسم ده')
          else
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
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Icon(icon, size: 22, color: p.text),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(text, maxLines: 1, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
          ),
        ),
      ],
    );
  }
}

/// "المكونات المختارة" with a count badge and removable lime chips.
class _SelectedCard extends StatelessWidget {
  const _SelectedCard({required this.selected, required this.emoji, required this.images, required this.onRemove});

  final Set<String> selected;
  final Map<String, String> emoji;
  final Map<String, String> images;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = selected.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : const Color(0xE6FFFCF7),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : const [BoxShadow(color: Color(0x10000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: _SectionTitle(icon: Icons.grid_view_rounded, text: 'المكونات المختارة'),
              ),
              const SizedBox(width: 8),
              // No badge until something is picked.
              if (count > 0)
              Container(
                height: 38,
                padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
                decoration: BoxDecoration(
                  color: AppColors.lime,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      count == 1 ? 'مكون واحد' : '${arNum(count)} مكونات',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded, size: 18, color: AppColors.lime),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (selected.isEmpty)
            Text(
              'لسه مختارتش حاجة. دوّر على مكون أو اختار من الأقسام اللي فوق.',
              style: TextStyle(fontSize: 15, height: 1.5, color: p.muted),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final i in selected)
                  _SelectedChip(label: i, emoji: emoji[i], image: images[i], onRemove: () => onRemove(i)),
              ],
            ),
        ],
      ),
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
    return Container(
      height: 52,
      padding: const EdgeInsetsDirectional.only(start: 18, end: 8),
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x22A9CF45), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink)),
          if (image != null) ...[
            const SizedBox(width: 8),
            ClipOval(
              child: AppImage(
                path: image,
                width: 34,
                height: 34,
                fallback: emoji == null
                    ? const SizedBox(width: 34, height: 34)
                    : Center(child: Text(emoji!, style: const TextStyle(fontSize: 24))),
              ),
            ),
          ] else if (emoji != null) ...[
            const SizedBox(width: 8),
            Text(emoji!, style: const TextStyle(fontSize: 24)),
          ],
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'شيل $label',
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, size: 17, color: AppColors.lime),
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

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count, required this.onTap});

  final IngredientCategory category;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: category.label,
      child: Material(
        color: p.isDark ? p.surface : category.tint,
        borderRadius: BorderRadius.circular(26),
        elevation: p.isDark ? 0 : 1.5,
        shadowColor: const Color(0x22000000),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Container(
            height: 124,
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: count > 0 ? AppColors.green : const Color(0x80FFFFFF), width: count > 0 ? 2 : 1),
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(child: _CategoryPicture(category: category, emojiSize: 40)),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            category.label,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text),
                          ),
                          const SizedBox(width: 5),
                          Icon(category.icon, size: 18, color: category.iconColor),
                        ],
                      ),
                    ),
                  ],
                ),
                if (count > 0)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppColors.green, shape: BoxShape.circle),
                      child: Text(
                        arNum(count),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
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
  const _CategorySheet({required this.category});

  final IngredientCategory category;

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
    final all = catalog.chips.where((i) => catalog.groupOf(i) == category).toList();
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
                hintStyle: TextStyle(color: p.muted),
                prefixIcon: Icon(Icons.search_rounded, color: p.text),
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
                filled: true,
                fillColor: p.isDark ? p.surface : const Color(0xFFF5EEE4),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: p.limeText, width: 1.5),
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
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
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

/// Glass-looking card that holds the active input mode.
class _InputCard extends StatelessWidget {
  const _InputCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: p.borderStrong),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [p.glassTop, p.glassBottom],
        ),
        boxShadow: p.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0F000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
      ),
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
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: p.limeGlow, blurRadius: 28),
                    ],
                  ),
                  // Stop button while listening (tap to finish early).
                  child: Icon(listening ? Icons.stop_rounded : Icons.mic_none_rounded,
                      color: AppColors.ink, size: listening ? 34 : 30),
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
              backgroundColor: AppColors.lime,
              foregroundColor: AppColors.ink,
              shape: const StadiumBorder(),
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
