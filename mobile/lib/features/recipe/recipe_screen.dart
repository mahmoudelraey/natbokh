import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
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
import '../../state/plan_state.dart';
import '../plan/plan_screen.dart' show showAddToPlanSheet;
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/ad_banner_slot.dart';
import '../../widgets/dish_image.dart';
import '../../widgets/common.dart';

/// Stars and comments from people who cooked it.
final dishRatingsProvider = FutureProvider.autoDispose.family<DishRatings, String>(
    (ref, id) => ref.read(apiClientProvider).fetchRatings(id));

/// A shared dish that isn't on this phone yet, from the server.
final sharedDishProvider = FutureProvider.autoDispose.family<Dish?, String>(
    (ref, id) => ref.read(apiClientProvider).fetchSharedDish(id));

/// Opens the share sheet with the dish's name, time and link (WhatsApp shows the link as a card).
Future<void> shareDish(BuildContext context, Dish dish) async {
  final text = '🍲 ${dish.name}\n'
      '⏱️ ${arNum(dish.minutes)} دقيقة · ${arNum(dish.ingredients.length)} مكونات\n'
      'الوصفة كاملة بالخطوات على تطبيق نطبخ إيه النهارده؟\n'
      '${ApiClient.shareLink(dish.id)}';
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    text: text,
    subject: dish.name,
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}

class RecipeScreen extends ConsumerStatefulWidget {
  const RecipeScreen({super.key, required this.dishId});

  final String dishId;

  @override
  ConsumerState<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends ConsumerState<RecipeScreen> {
  static const _heroHeight = 390.0;

  /// How far the white sheet slides over the photo.
  static const _overlap = 26.0;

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
    final dish = findDish(ref, widget.dishId) ?? ref.watch(sharedDishProvider(widget.dishId)).value;
    if (dish == null) {
      // Not on this phone (a shared link): ask the server.
      final remote = ref.watch(sharedDishProvider(widget.dishId));
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'رجوع',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          ),
        ),
        body: Center(
          child: remote.isLoading
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(remote.hasError ? 'مش قادرين نوصل للسيرفر، اتأكد من النت' : 'الوصفة مش موجودة',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 17, color: p.muted)),
                      if (remote.hasError) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => ref.invalidate(sharedDishProvider(widget.dishId)),
                          child: const Text('جرّب تاني'),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      );
    }

    final favorite = ref.watch(favoritesProvider).any((d) => d.id == dish.id);
    final inPlan = ref.watch(planProvider).timesPlanned(dish.id) > 0;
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
            child: _Hero(dish: dish, match: match, bottomInset: _overlap),
          ),
          PositionedDirectional(
            top: top + 14,
            start: 20,
            child: GlassCircleButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'رجوع',
              // Opened from a shared link: nothing to go back to, so go home.
              onTap: () => context.canPop() ? context.pop() : context.go('/'),
            ),
          ),
          PositionedDirectional(
            top: top + 14,
            end: 132,
            child: GlassCircleButton(
              icon: inPlan ? Icons.event_available_rounded : Icons.calendar_month_rounded,
              tooltip: 'أضف لخطة الأسبوع',
              onTap: () => showAddToPlanSheet(context, dish),
            ),
          ),
          PositionedDirectional(
            top: top + 14,
            end: 76,
            child: Builder(
              builder: (context) => GlassCircleButton(
                icon: Icons.share_rounded,
                tooltip: 'شارك الوصفة',
                onTap: () => shareDish(context, dish),
              ),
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
            top: _heroHeight + top - _overlap,
            child: Container(
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // (Name and "what's missing" are on the photo.)
                            // Trusted AI dishes are in the catalog: no warning.
                            if (isAiDish(dish.id) && catalog.dishById(dish.id) == null) ...[
                              const _AiNotice(),
                              const SizedBox(height: 18),
                            ],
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
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: p.text)),
                                const SizedBox(width: 6),
                                Text('(${arNum(dish.ingredients.length)})',
                                    style: TextStyle(fontSize: 15, color: p.muted)),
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
                            Container(
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                              children: [
                                for (final i in dish.ingredients) ...[
                                  if (i != dish.ingredients.first)
                                    Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.border),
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
                            ),
                            if (match.assumed.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _CheckBasicsNote(names: match.assumed),
                            ],
                            _RatingsSection(dishId: dish.id),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
                      child: Column(
                        children: [
                          // Like the dish cards: the main action + a round "add to menu".
                          Row(
                            children: [
                              Expanded(
                                child: PrimaryCta(
                                  compact: true,
                                  label: 'يلا نبدأ الطبخ',
                                  icon: Icons.soup_kitchen_outlined,
                                  onTap: () => context.push('/cook/${dish.id}'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _AddToMenuButton(dish: dish),
                            ],
                          ),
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
      // Counted on "الأكتر طبخاً النهارده" in the background; "وصفاتي" needs a login.
      unawaited(saveCooked(ProviderScope.containerOf(context, listen: false), widget.dish));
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
/// Round orange "add to today's menu" button (same as on the dish cards).
class _AddToMenuButton extends ConsumerWidget {
  const _AddToMenuButton({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inMenu = ref.watch(menuProvider).contains(dish.id);
    final label = inMenu ? 'في منيو النهارده، دوس عشان تشيلها' : 'أضف لمنيو النهارده';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: inMenu ? AppColors.cook : AppColors.menu,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              ref.read(menuProvider.notifier).toggle(dish);
              showMessage(
                context,
                inMenu ? 'اتشالت من منيو النهارده' : 'اتضافت لمنيو النهارده',
                actionLabel: inMenu ? null : 'المنيو',
                onAction: () => context.push('/menu'),
                duration: const Duration(seconds: 3),
              );
            },
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (inMenu ? AppColors.cook : AppColors.menu).withValues(alpha: 0.4),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                inMenu ? Icons.playlist_add_check_rounded : Icons.restaurant_menu_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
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
        color: p.limeTint,
        borderRadius: BorderRadius.circular(14),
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

/// The dish photo with its name on a dark fade, like the suggestion cards.
class _Hero extends StatelessWidget {
  const _Hero({required this.dish, required this.match, required this.bottomInset});

  final Dish dish;
  final DishMatch match;

  /// Space at the bottom hidden under the sheet.
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DishPhoto(dish: dish, platePosition: const Alignment(0, -0.2)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.22, 0.5, 1],
              colors: [Color(0x59000000), Color(0x00000000), Color(0x00000000), Color(0xE60B0D14)],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: bottomInset + 18,
          child: _TitleRow(dish: dish, match: match),
        ),
      ],
    );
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
        const SizedBox(height: 10),
        Text(dish.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 30,
                height: 1.25,
                fontWeight: FontWeight.w900,
                color: AppColors.white)),
        if (dish.subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(dish.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: AppColors.onPhotoMuted)),
        ],
        if (dish.imageCredit case final credit?) _PhotoCredit(credit: credit),
      ],
    );
  }
}

/// The photographer of a Pexels photo (their licence asks for a credit and a link).
class _PhotoCredit extends StatelessWidget {
  const _PhotoCredit({required this.credit});

  final ImageCredit credit;

  @override
  Widget build(BuildContext context) {
    final url = credit.url;
    return Semantics(
      link: url != null,
      label: 'صورة ${credit.name} من ${credit.source}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            '📷 ${credit.name} · ${credit.source}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 12, color: AppColors.onPhotoMuted),
          ),
        ),
      ),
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
      color: p.limeTint,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chat_outlined, size: 18, color: p.limeText),
              const SizedBox(width: 6),
              Text(
                'ابعت الناقص واتساب',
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

/// Time · servings (with − / +) · level, in one card split in three.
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
    final valueStyle = TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text);

    Widget cell(IconData icon, String label, Widget value) => Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: p.muted),
                  const SizedBox(width: 4),
                  Text(label, style: TextStyle(fontSize: 13, color: p.muted)),
                ],
              ),
              const SizedBox(height: 6),
              // Long values shrink instead of wrapping.
              FittedBox(fit: BoxFit.scaleDown, child: value),
            ],
          ),
        );
    Widget divider() => Container(width: 1, height: 38, color: p.border);

    return Container(
      height: 82,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          cell(Icons.schedule_rounded, 'الوقت', Text('${arNum(dish.minutes)} دقيقة', style: valueStyle)),
          divider(),
          cell(
            Icons.people_alt_outlined,
            'الأفراد',
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _StepperButton(icon: Icons.remove, label: 'قلّل', onTap: () => onChange(servings - 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(arNum(servings), style: valueStyle),
                ),
                _StepperButton(icon: Icons.add, label: 'زوّد', highlight: true, onTap: () => onChange(servings + 1)),
              ],
            ),
          ),
          divider(),
          cell(Icons.signal_cellular_alt_rounded, 'المستوى', Text(dish.level, style: valueStyle)),
        ],
      ),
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
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: highlight ? AppColors.lime : p.surface2,
            borderRadius: BorderRadius.circular(9),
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

/// One ingredient row (inside the ingredients card): status · name · amount.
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
    final (Color color, IconData icon, String? tag) = switch (state) {
      _Have.missing => (AppColors.skip, Icons.close_rounded, 'ناقص'),
      _Have.check => (AppColors.menu, Icons.question_mark_rounded, 'اتأكد'),
      _Have.yes => (AppColors.cook, Icons.check_rounded, null),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              ingredient.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${arQty(qty)} ${ingredient.unit}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.muted)),
              if (tag != null)
                Text(tag, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
            ],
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
        const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.menu),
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

/// "التقييمات": average stars and the newest comments. Nothing while there are none
/// (or offline), so the page never waits for it.
class _RatingsSection extends ConsumerWidget {
  const _RatingsSection({required this.dishId});

  final String dishId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final ratings = ref.watch(dishRatingsProvider(dishId)).value;
    if (ratings == null || ratings.count == 0) return const SizedBox.shrink();
    final average = ratings.average.toStringAsFixed(1).replaceAll('.0', '');
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('التقييمات',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
              const Spacer(),
              const Icon(Icons.star_rounded, color: AppColors.amber, size: 22),
              const SizedBox(width: 4),
              Text(arNum(average),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(width: 6),
              Text('(${arNum(ratings.count)} تقييم)', style: TextStyle(fontSize: 14, color: p.muted)),
            ],
          ),
          for (final r in ratings.reviews) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(r.name ?? 'حد طبخها',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      ),
                      for (var i = 1; i <= 5; i++)
                        Icon(i <= r.stars ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 16, color: i <= r.stars ? AppColors.amber : p.faint),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(r.comment, style: TextStyle(fontSize: 14, height: 1.5, color: p.muted)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
