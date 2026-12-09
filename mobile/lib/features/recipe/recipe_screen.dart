import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../models/dish.dart';
import '../../services/api_client.dart';
import '../../state/ai_state.dart';
import '../../state/cooked_actions.dart';
import '../../state/favorites_state.dart';
import '../../state/history_state.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/ad_banner_slot.dart';
import '../../widgets/app_image.dart';
import '../../widgets/common.dart';
import '../../widgets/plate_illustration.dart';

class RecipeScreen extends ConsumerStatefulWidget {
  const RecipeScreen({super.key, required this.dishId});

  final String dishId;

  @override
  ConsumerState<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends ConsumerState<RecipeScreen> {
  static const _heroHeight = 330.0;

  int? _servings;

  Future<void> _shareMissing(List<String> missing) async {
    final text = StringBuffer('محتاجين من البقالة:\n');
    for (final m in missing) {
      text.writeln('• $m');
    }
    text.write('\nمن تطبيق نطبخ إيه النهارده؟');

    final uri =
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text.toString())}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showSoon(context, 'مش قادرين نفتح واتساب');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final catalog = ref.watch(catalogProvider);
    ref.watch(aiProvider); // AI dishes live there, not in the catalog
    final dish = findDish(ref, widget.dishId);
    if (dish == null) {
      return const Scaffold(body: Center(child: Text('الوصفة مش موجودة')));
    }

    final favorite = ref.watch(favoritesProvider).any((d) => d.id == dish.id);
    final kitchen = ref.watch(kitchenProvider);
    final match = matchDish(dish, kitchen.selected, catalog.staples);
    final servings = _servings ?? dish.baseServings;
    final factor = servings / dish.baseServings;
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _heroHeight + top,
            child: _Hero(dish: dish),
          ),
          PositionedDirectional(
            top: top + 14,
            start: 20,
            child: GlassCircleButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'رجوع',
              onTap: () => context.pop(),
            ),
          ),
          PositionedDirectional(
            top: top + 14,
            end: 20,
            child: GlassCircleButton(
              icon: favorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              tooltip: favorite ? 'شيلها من المفضلة' : 'أضف للمفضلة',
              onTap: () {
                final added = ref.read(favoritesProvider.notifier).toggle(dish);
                showSoon(context, added ? 'اتضافت للمفضلة ❤️' : 'اتشالت من المفضلة');
              },
            ),
          ),
          Positioned.fill(
            top: _heroHeight + top - 40,
            child: Container(
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(40)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 28, 22, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _TitleRow(dish: dish, match: match),
                            // Trusted AI dishes are in the catalog: no warning.
                            if (isAiDish(dish.id) && catalog.dishById(dish.id) == null) ...[
                              const SizedBox(height: 14),
                              const _AiNotice(),
                            ],
                            const SizedBox(height: 22),
                            _StatsRow(
                              dish: dish,
                              servings: servings,
                              onChange: (v) => setState(
                                  () => _servings = v.clamp(1, 12).toInt()),
                            ),
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Text('المكونات',
                                    style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: p.text)),
                                const Spacer(),
                                if (match.missing.isNotEmpty)
                                  _SharePill(
                                    onTap: () => _shareMissing(match.missing),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // One ingredient per row: names and quantities like
                            // "١ معلقة صغيرة" always have room.
                            Column(
                              children: [
                                for (final i in dish.ingredients) ...[
                                  if (i != dish.ingredients.first) const SizedBox(height: 10),
                                  _IngredientTile(
                                    ingredient: i,
                                    qty: i.qty * factor,
                                    state: match.missing.contains(i.name)
                                        ? _Have.missing
                                        : match.assumed.contains(i.name)
                                            ? _Have.check
                                            : _Have.yes,
                                  ),
                                ],
                              ],
                            ),
                            if (match.assumed.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _CheckBasicsNote(names: match.assumed),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
                      child: Column(
                        children: [
                          PrimaryCta(
                            label: 'يلا نبدأ الطبخ',
                            icon: Icons.soup_kitchen_outlined,
                            onTap: () => context.push('/cook/${dish.id}'),
                          ),
                          const SizedBox(height: 10),
                          _AddToMenuButton(dish: dish),
                          const SizedBox(height: 4),
                          _SkipStepsButton(dish: dish),
                          const AdBannerSlot(),
                        ],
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

/// "عارف الخطوات؟ طبختها خلاص": the user knows this recipe, so skip cook mode
/// and save it straight to today in "وصفاتي" (and tick it in the menu).
class _SkipStepsButton extends ConsumerStatefulWidget {
  const _SkipStepsButton({required this.dish});

  final Dish dish;

  @override
  ConsumerState<_SkipStepsButton> createState() => _SkipStepsButtonState();
}

class _SkipStepsButtonState extends ConsumerState<_SkipStepsButton> {
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    if (ref.read(sessionProvider) == null) {
      ref.read(menuProvider.notifier).markCooked(widget.dish.id);
      showLoginToSave(context);
      return;
    }
    setState(() => _busy = true);
    final result = await saveCooked(ProviderScope.containerOf(context, listen: false), widget.dish);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case SaveCookedResult.saved:
        showSoon(context, 'اتسجّلت في وصفاتي النهارده… بالهنا والشفا 😋');
      case SaveCookedResult.notLoggedIn:
        showLoginToSave(context);
      case SaveCookedResult.failed:
        showSoon(context, 'مش قادرين نوصل للسيرفر، اتأكد من النت وجرّب تاني');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final history = ref.watch(historyProvider).value ?? const <CookedItem>[];
    final done = cookedToday(history, widget.dish.id, DateTime.now());
    return SizedBox(
      height: 44,
      width: double.infinity,
      child: TextButton.icon(
        onPressed: done || _busy ? null : _save,
        style: TextButton.styleFrom(
          foregroundColor: p.limeText,
          disabledForegroundColor: done ? AppColors.green : p.muted,
        ),
        icon: _busy
            ? const SizedBox(
                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.green))
            : Icon(done ? Icons.check_circle_rounded : Icons.fast_forward_rounded, size: 20),
        label: Text(
          done ? 'اتسجّلت في وصفاتي النهارده' : 'عارف الخطوات؟ سجّلها إنك طبختها',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// "أضف لمنيو النهارده" / "في المنيو ✓": cook several dishes for the same meal.
class _AddToMenuButton extends ConsumerWidget {
  const _AddToMenuButton({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final menu = ref.watch(menuProvider);
    final inMenu = menu.contains(dish.id);
    final radius = BorderRadius.circular(28);
    return Row(
      children: [
        Expanded(
          child: Material(
            color: inMenu ? p.limeTint : p.surface,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: () {
                ref.read(menuProvider.notifier).toggle(dish);
                showSoon(context, inMenu ? 'اتشالت من منيو النهارده' : 'اتضافت لمنيو النهارده 🍽');
              },
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: AppColors.green.withValues(alpha: inMenu ? 0.9 : 0.5), width: 1.4),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(inMenu ? Icons.check_circle_rounded : Icons.playlist_add_rounded,
                        size: 22, color: inMenu ? AppColors.green : p.text),
                    const SizedBox(width: 8),
                    Text(inMenu ? 'في منيو النهارده' : 'أضف لمنيو النهارده',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (menu.dishes.isNotEmpty) ...[
          const SizedBox(width: 10),
          // Open the menu (shows how many dishes it has).
          Material(
            color: p.surface,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: () => context.push('/menu'),
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
                child: Row(
                  children: [
                    Icon(Icons.restaurant_menu_rounded, size: 20, color: p.text),
                    const SizedBox(width: 6),
                    Text('المنيو (${arNum(menu.dishes.length)})',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _AiNotice extends StatelessWidget {
  const _AiNotice();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: p.limeDeep,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 18, color: p.limeText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'وصفة من المساعد الذكي. راجع المقادير قبل ما تطبخ.',
              style: TextStyle(fontSize: 14, color: p.limeText),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final plate = ColoredBox(
      color: dish.cardColor,
      child: Center(
        child: PlateIllustration(
          size: 200,
          baseColor: dish.baseColor,
          toppingColor: dish.toppingColor,
        ),
      ),
    );
    // No wide photo: the card photo on its color, then the drawn plate.
    final card = dish.cardImage == null
        ? plate
        : ColoredBox(
            color: dish.cardColor,
            child: Center(
              child: AppImage(path: dish.cardImage, width: 230, height: 230, fit: BoxFit.contain, fallback: plate),
            ),
          );
    return AppImage(path: dish.heroImage, fit: BoxFit.cover, fallback: card);
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.dish, required this.match});

  final Dish dish;
  final DishMatch match;

  String get _missingLabel => switch (match.missing.length) {
        1 => 'ناقص مكون واحد',
        2 => 'ناقص مكونين',
        final n => 'ناقص ${arNum(n)} مكونات',
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final complete = match.isComplete;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: complete ? AppColors.lime : AppColors.coral,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            complete ? Icons.check_circle_rounded : Icons.warning_rounded,
            size: 17,
            color: AppColors.ink,
          ),
          const SizedBox(width: 6),
          Text(
            complete ? 'كل المكونات عندك' : _missingLabel,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );

    // Badge on its own line, so long (AI) names get the full width.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        badge,
        const SizedBox(height: 12),
        Text(dish.name,
            style: TextStyle(
                fontSize: 30,
                height: 1.3,
                fontWeight: FontWeight.w800,
                color: p.text)),
        const SizedBox(height: 6),
        SectionLabel(dish.subtitle, size: 17),
      ],
    );
  }
}

class _SharePill extends StatelessWidget {
  const _SharePill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.limeDeep,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chat_outlined, size: 18, color: p.limeText),
              const SizedBox(width: 6),
              Text(
                'شارك الناقص على واتساب',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.limeText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.dish,
    required this.servings,
    required this.onChange,
  });

  final Dish dish;
  final int servings;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final valueStyle =
        TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.text);

    Widget tile(String label, Widget value) => Expanded(
          child: Container(
            height: 92,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SectionLabel(label, size: 15),
                // Long values ("سهلة جدًا", stepper on a narrow phone) shrink
                // instead of wrapping out of the fixed-height tile.
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: value,
                  ),
                ),
              ],
            ),
          ),
        );

    return Row(
      children: [
        tile('الوقت', Text('${arNum(dish.minutes)} د', style: valueStyle)),
        const SizedBox(width: 10),
        tile(
          'الأفراد',
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepperButton(
                icon: Icons.remove,
                label: 'قلّل',
                onTap: () => onChange(servings - 1),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(arNum(servings), style: valueStyle),
              ),
              _StepperButton(
                icon: Icons.add,
                label: 'زوّد',
                highlight: true,
                onTap: () => onChange(servings + 1),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        tile('المستوى', Text(dish.level, style: valueStyle)),
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: highlight ? AppColors.lime : p.surface2,
            shape: BoxShape.circle,
          ),
          child: Icon(icon,
              size: 18, color: highlight ? AppColors.ink : p.text),
        ),
      ),
    );
  }
}

/// Does the user have this ingredient? `check` = a basic we assume they have.
enum _Have { yes, check, missing }

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({
    required this.ingredient,
    required this.qty,
    required this.state,
  });

  final RecipeIngredient ingredient;
  final double qty;
  final _Have state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color accent, IconData icon, String prefix, Color bg, Color textColor) = switch (state) {
      _Have.missing => (AppColors.coral, Icons.add_rounded, 'ناقص ', p.coralTint, p.coralText),
      _Have.check => (
          AppColors.amber,
          Icons.question_mark_rounded,
          'اتأكد · ',
          AppColors.amber.withValues(alpha: p.isDark ? 0.12 : 0.18),
          p.muted
        ),
      _Have.yes => (AppColors.lime, Icons.check_rounded, '', p.surface, p.muted),
    };
    final highlighted = state != _Have.yes;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: highlighted ? accent : p.border,
          width: highlighted ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: AppColors.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingredient.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.text,
                  ),
                ),
                Text(
                  '$prefix${arQty(qty)} ${ingredient.unit}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, height: 1.4, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "اتأكد إن عندك: زيت، ملح" under the ingredients.
class _CheckBasicsNote extends StatelessWidget {
  const _CheckBasicsNote({required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.amber),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'اتأكد إن عندك: ${names.join('، ')}. دي أساسيات بنفترض إنها في كل بيت، فمش بنحسبها ناقصة.',
            style: TextStyle(fontSize: 13, height: 1.5, color: p.muted),
          ),
        ),
      ],
    );
  }
}
