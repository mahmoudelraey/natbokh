import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../models/dish.dart';
import '../../state/favorites_state.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../state/plan_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// "٢"، "نص"، "١٫٥".
String _qty(double q) {
  if (q == q.roundToDouble()) return arNum(q.round());
  if (q == 0.5) return 'نص';
  return arNum(q.toStringAsFixed(1));
}

String _amounts(MenuIngredient i) => i.amounts.map((a) => '${_qty(a.$1)} ${a.$2}'.trim()).join(' + ');

String _emoji(String? e) => e == null ? '' : '$e ';

String _date(DateTime d) => '${arNum(d.day)}/${arNum(d.month)}';

/// "خطة الأسبوع": dishes for each meal of the next 7 days, and one shopping list
/// for all of them. Kept on the phone; past days drop off by themselves.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key, this.shopping = false});

  /// Open on the shopping list.
  final bool shopping;

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late bool _shopping = widget.shopping;

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تفضّي الخطة؟'),
        content: const Text('هتتشال كل الأكلات من خطة الأسبوع وقائمة المشتريات.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('فضّيها')),
        ],
      ),
    );
    if (ok == true) await ref.read(planProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plan = ref.watch(planProvider);
    final count = plan.entries.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'اقفل',
                    size: 52,
                    onTap: () => context.canPop() ? context.pop() : context.go('/'),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text('خطة الأسبوع',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                        Text(
                          count == 0
                              ? 'اختار أكلات الأيام الجاية'
                              : '${arNum(count)} ${count == 1 ? 'أكلة' : count == 2 ? 'أكلتين' : 'أكلات'} · ${arNum(kPlanDays)} أيام',
                          style: TextStyle(fontSize: 14, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  if (count > 0)
                    IconButton(
                      tooltip: 'فضّي الخطة',
                      icon: Icon(Icons.delete_sweep_outlined, color: p.muted),
                      onPressed: _confirmClear,
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SelectPill(
                      label: 'الأيام',
                      icon: Icons.calendar_month_rounded,
                      selected: !_shopping,
                      onTap: () => setState(() => _shopping = false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectPill(
                      label: 'المشتريات',
                      icon: Icons.shopping_basket_outlined,
                      selected: _shopping,
                      onTap: () => setState(() => _shopping = true),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _shopping ? _ShoppingList(plan: plan) : _Days(plan: plan)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- days

class _Days extends ConsumerWidget {
  const _Days({required this.plan});

  final WeekPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 24),
      children: [
        for (final day in planDays(now)) ...[
          _DayCard(day: day, entries: plan.on(day), today: day == planDays(now).first),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({required this.day, required this.entries, required this.today});

  final DateTime day;
  final List<PlanEntry> entries;
  final bool today;

  void _cookToday(BuildContext context, WidgetRef ref) {
    final added = ref.read(menuProvider.notifier).addAll([for (final e in entries) (e.dish, e.meal.label)]);
    showSoon(context, added == 0 ? 'أكلات النهارده في المنيو خلاص' : 'اتضافت لمنيو النهارده');
    context.push('/menu');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: today ? p.accent2.withValues(alpha: 0.6) : p.border),
        boxShadow: p.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(planDayLabel(day),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(width: 8),
              Text(_date(day), style: TextStyle(fontSize: 14, color: p.muted)),
              const Spacer(),
              TextButton.icon(
                onPressed: () => showPickDishSheet(context, day),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('أضف أكلة'),
              ),
            ],
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('لسه مفيش أكلات', style: TextStyle(fontSize: 14, color: p.faint)),
            )
          else
            for (final meal in Meal.values)
              if (entries.where((e) => e.meal == meal).isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 6),
                  child: Row(
                    children: [
                      Icon(meal.icon, size: 16, color: p.muted),
                      const SizedBox(width: 6),
                      Text(meal.label,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.muted)),
                    ],
                  ),
                ),
                for (final e in entries.where((e) => e.meal == meal)) _EntryTile(entry: e),
              ],
          if (today && entries.isNotEmpty) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () => _cookToday(context, ref),
              icon: const Icon(Icons.soup_kitchen_outlined),
              label: const Text('اطبخ أكلات النهارده'),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryTile extends ConsumerWidget {
  const _EntryTile({required this.entry});

  final PlanEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final dish = entry.dish;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/recipe/${dish.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            DishThumb(dish: dish, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dish.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                  Text('${arNum(dish.minutes)} دقيقة', style: TextStyle(fontSize: 13, color: p.muted)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'شيلها من الخطة',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, color: p.muted),
              onPressed: () => ref.read(planProvider.notifier).remove(entry),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- shopping list

class _ShoppingList extends ConsumerWidget {
  const _ShoppingList({required this.plan});

  final WeekPlan plan;

  Future<void> _share(BuildContext context, List<MenuIngredient> toBuy, Set<String> bought) async {
    final text = StringBuffer('🛒 مشتريات الأسبوع:\n');
    for (final i in toBuy) {
      if (!bought.contains(i.name)) text.writeln('• ${i.name} (${_amounts(i)})');
    }
    text.write('\nمن تطبيق نطبخ إيه النهارده؟');
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: text.toString(),
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final catalog = ref.watch(catalogProvider);
    final kitchen = ref.watch(kitchenProvider);
    final all = combineIngredients(plan.dishes);
    if (all.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: Text('القائمة هتتعمل لوحدها من أكلات الخطة. ضيف أكلات للأيام الأول.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.6, color: p.muted)),
        ),
      );
    }
    final staples = all.where((i) => catalog.staples.contains(i.name)).toList();
    final have = all.where((i) => !catalog.staples.contains(i.name) && kitchen.selected.contains(i.name)).toList();
    final toBuy =
        all.where((i) => !catalog.staples.contains(i.name) && !kitchen.selected.contains(i.name)).toList();
    final left = toBuy.where((i) => !plan.bought.contains(i.name)).length;

    Widget title(String text, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Row(
            children: [
              Expanded(
                  child: Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text))),
              if (trailing != null) trailing,
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
      children: [
        if (toBuy.isNotEmpty) ...[
          title(
            left == 0 ? 'اشتريت كل حاجة 🎉' : 'محتاج تشتري (${arNum(left)})',
            trailing: Builder(
              builder: (context) => TextButton.icon(
                onPressed: left == 0 ? null : () => _share(context, toBuy, plan.bought),
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('ابعت القائمة'),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                for (final i in toBuy) ...[
                  if (i != toBuy.first) Divider(height: 1, indent: 14, endIndent: 14, color: p.border),
                  _BuyTile(
                    ingredient: i,
                    emoji: catalog.emoji[i.name],
                    bought: plan.bought.contains(i.name),
                    onTap: () => ref.read(planProvider.notifier).toggleBought(i.name),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (have.isNotEmpty) ...[
          title('عندك'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in have) _Chip('${_emoji(catalog.emoji[i.name])}${i.name} · ${_amounts(i)}', p.limeTint, p.limeText),
          ]),
        ],
        if (staples.isNotEmpty) ...[
          title('اتأكد إنهم عندك'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in staples) _Chip('${_emoji(catalog.emoji[i.name])}${i.name}', p.surface2, p.muted),
          ]),
        ],
      ],
    );
  }
}

class _BuyTile extends StatelessWidget {
  const _BuyTile({required this.ingredient, required this.emoji, required this.bought, required this.onTap});

  final MenuIngredient ingredient;
  final String? emoji;
  final bool bought;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return CheckboxListTile(
      value: bought,
      onChanged: (_) => onTap(),
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: p.accent2,
      dense: true,
      title: Text('${emoji == null ? '' : '$emoji '}${ingredient.name}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: bought ? p.faint : p.text,
            decoration: bought ? TextDecoration.lineThrough : null,
          )),
      subtitle: Text('${_amounts(ingredient)} · ${ingredient.dishes.join('، ')}',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.muted)),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.bg, this.fg);

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Text(text, style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w600)),
      );
}

// ---------------------------------------------------------------- adding dishes

/// Pick a meal and a dish (favorites first, or search the catalog) for [day].
Future<void> showPickDishSheet(BuildContext context, DateTime day) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PickDishSheet(day: day),
    );

class _PickDishSheet extends ConsumerStatefulWidget {
  const _PickDishSheet({required this.day});

  final DateTime day;

  @override
  ConsumerState<_PickDishSheet> createState() => _PickDishSheetState();
}

class _PickDishSheetState extends ConsumerState<_PickDishSheet> {
  Meal _meal = Meal.lunch;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final favorites = ref.watch(favoritesProvider);
    final catalog = ref.watch(catalogProvider);
    final plan = ref.watch(planProvider);
    final ids = <String>{};
    final all = [
      for (final d in [...favorites, ...catalog.dishes])
        if (ids.add(d.id)) d,
    ];
    final q = _query.trim();
    final List<Dish> shown;
    if (q.isNotEmpty) {
      shown = all.where((d) => arMatches(d.name, q)).toList();
    } else {
      // Favorites first, then dishes that suit this meal.
      final favIds = {for (final f in favorites) f.id};
      shown = [...all]..sort((a, b) {
          int rank(Dish d) => favIds.contains(d.id) ? 0 : d.meals.contains(_meal) ? 1 : 2;
          return rank(a) - rank(b);
        });
    }

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('أكلة ${planDayLabel(widget.day)} ${_date(widget.day)}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final m in Meal.values) ...[
                  if (m != Meal.values.first) const SizedBox(width: 8),
                  Expanded(
                    child: SelectPill(
                      label: m.label,
                      icon: m.icon,
                      compact: true,
                      selected: _meal == m,
                      onTap: () => setState(() => _meal = m),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'دوّر على أكلة…',
                prefixIcon: Icon(Icons.search_rounded, color: p.muted),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text('مفيش أكلة بالاسم ده', style: TextStyle(color: p.muted)))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final d = shown[i];
                        final added = plan.has(widget.day, _meal, d.id);
                        final fav = favorites.any((f) => f.id == d.id);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: DishThumb(dish: d, size: 44),
                          title: Text(d.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                          subtitle: Text('${arNum(d.minutes)} دقيقة${fav ? ' · ❤️ في المفضلة' : ''}',
                              style: TextStyle(fontSize: 13, color: p.muted)),
                          trailing: Icon(added ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                              color: added ? AppColors.green : p.muted),
                          onTap: added
                              ? null
                              : () {
                                  ref.read(planProvider.notifier).add(widget.day, _meal, d);
                                  Navigator.of(context).pop();
                                  showSoon(context,
                                      'اتضافت لـ${_meal.label} ${planDayLabel(widget.day)}');
                                },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// From a recipe: pick the day and meal for [dish].
Future<void> showAddToPlanSheet(BuildContext context, Dish dish) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddToPlanSheet(dish: dish),
    );

class _AddToPlanSheet extends ConsumerStatefulWidget {
  const _AddToPlanSheet({required this.dish});

  final Dish dish;

  @override
  ConsumerState<_AddToPlanSheet> createState() => _AddToPlanSheetState();
}

class _AddToPlanSheetState extends ConsumerState<_AddToPlanSheet> {
  late DateTime _day = planDays().first;
  late Meal _meal = widget.dish.meals.length == 1 ? widget.dish.meals.first : Meal.lunch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final plan = ref.watch(planProvider);
    final added = plan.has(_day, _meal, widget.dish.id);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('أضف ${widget.dish.name} لخطة الأسبوع',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 14),
            Text('اليوم', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.muted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final d in planDays())
                  SelectPill(
                    label: '${planDayLabel(d)} ${_date(d)}',
                    compact: true,
                    height: 40,
                    selected: _day == d,
                    onTap: () => setState(() => _day = d),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('الوجبة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.muted)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final m in Meal.values) ...[
                  if (m != Meal.values.first) const SizedBox(width: 8),
                  Expanded(
                    child: SelectPill(
                      label: m.label,
                      icon: m.icon,
                      compact: true,
                      selected: _meal == m,
                      onTap: () => setState(() => _meal = m),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: added
                  ? null
                  : () {
                      ref.read(planProvider.notifier).add(_day, _meal, widget.dish);
                      Navigator.of(context).pop();
                      showSoon(context, 'اتضافت لـ${_meal.label} ${planDayLabel(_day)} 📅');
                    },
              child: Text(added ? 'موجودة في اليوم ده خلاص' : 'أضف للخطة'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/plan');
              },
              child: const Text('افتح خطة الأسبوع'),
            ),
          ],
        ),
      ),
    );
  }
}
