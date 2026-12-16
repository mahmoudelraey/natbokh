import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../models/dish.dart';
import '../../state/kitchen_state.dart';
import '../../state/menu_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// "منيو النهارده": the dishes the user will cook today, everything they need
/// (what they have and what's missing), and cooking dish after dish.
class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key});

  String _qty(double q) {
    if (q == q.roundToDouble()) return arNum(q.round());
    if ((q * 2) == (q * 2).roundToDouble() && q < 1) return 'نص';
    return q.toStringAsFixed(1).replaceAllMapped(RegExp(r'\d'), (m) => arNum(int.parse(m[0]!)));
  }

  String _duration(int minutes) {
    if (minutes < 60) return '${arNum(minutes)} دقيقة';
    final h = minutes ~/ 60, m = minutes % 60;
    final hours = h == 1 ? 'ساعة' : h == 2 ? 'ساعتين' : '${arNum(h)} ساعات';
    return m == 0 ? hours : '$hours و${arNum(m)} دقيقة';
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تفضّي المنيو؟'),
        content: const Text('هتتشال كل الأكلات من منيو النهارده.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('فضّيه')),
        ],
      ),
    );
    if (ok == true) await ref.read(menuProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final menu = ref.watch(menuProvider);
    final notifier = ref.read(menuProvider.notifier);
    final kitchen = ref.watch(kitchenProvider);
    final catalog = ref.watch(catalogProvider);
    final emoji = catalog.emoji;

    final all = combineIngredients(menu.dishes);
    final staples = all.where((i) => catalog.staples.contains(i.name)).toList();
    final have = all.where((i) => !catalog.staples.contains(i.name) && kitchen.selected.contains(i.name)).toList();
    final missing =
        all.where((i) => !catalog.staples.contains(i.name) && !kitchen.selected.contains(i.name)).toList();
    final next = menu.next;

    Widget chip(MenuIngredient i, Color bg, Color fg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Text(
            '${emoji[i.name] ?? ''}${i.name} · ${i.amounts.map((a) => '${_qty(a.$1)} ${a.$2}').join(' + ')}',
            style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w600),
          ),
        );

    Widget section(String title, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
              ),
              if (trailing != null) trailing,
            ],
          ),
        );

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
                    onTap: () => context.pop(),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text('منيو النهارده',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                        if (menu.dishes.isNotEmpty)
                          Text(
                            '${arNum(menu.dishes.length)} ${menu.dishes.length == 1 ? 'أكلة' : menu.dishes.length == 2 ? 'أكلتين' : 'أكلات'}'
                            ' · حوالي ${_duration(menu.totalMinutes)}',
                            style: TextStyle(fontSize: 14, color: p.muted),
                          ),
                      ],
                    ),
                  ),
                  if (menu.dishes.isNotEmpty)
                    IconButton(
                      tooltip: 'فضّي المنيو',
                      icon: Icon(Icons.delete_sweep_outlined, color: p.muted),
                      onPressed: () => _confirmClear(context, ref),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: menu.dishes.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.restaurant_menu_rounded, size: 52, color: p.subtle),
                          const SizedBox(height: 14),
                          Text(
                            'المنيو فاضي. اختار من كل الأكلات، '
                            'أو اطلب من الذكاء الاصطناعي "منيو كامل".',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 15, height: 1.6, color: p.muted),
                          ),
                          const SizedBox(height: 20),
                          PrimaryCta(
                            label: 'اقترح عليّا منيو كامل',
                            icon: Icons.auto_awesome,
                            onTap: () {
                              // A full menu is a meal, not appetizers or sweets.
                              if (!ref.read(kitchenProvider).meal.isMainMeal) {
                                ref.read(kitchenProvider.notifier).setMeal(Meal.lunch);
                              }
                              context.pushReplacement('/ai?combo=1');
                            },
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () => context.push('/dishes'),
                            icon: const Icon(Icons.menu_book_rounded),
                            label: const Text('اختار من كل الأكلات'),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
                      children: [
                        section('الأكلات',
                            trailing: TextButton.icon(
                              onPressed: () => context.push('/dishes'),
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: const Text('زوّد أكلة'),
                            )),
                        for (var i = 0; i < menu.dishes.length; i++) ...[
                          _MenuDishTile(
                            index: i,
                            count: menu.dishes.length,
                            dish: menu.dishes[i],
                            course: menu.courses[menu.dishes[i].id],
                            cooked: menu.cooked.contains(menu.dishes[i].id),
                            onOpen: () => context.push('/recipe/${menu.dishes[i].id}'),
                            onRemove: () => notifier.remove(menu.dishes[i].id),
                            onUp: () => notifier.move(menu.dishes[i].id, -1),
                            onDown: () => notifier.move(menu.dishes[i].id, 1),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (missing.isNotEmpty) ...[
                          section('ناقصك',
                              trailing: Text('${arNum(missing.length)}',
                                  style: TextStyle(color: p.coralText, fontWeight: FontWeight.w800))),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final i in missing) chip(i, p.coralTint, p.coralText),
                          ]),
                        ],
                        if (have.isNotEmpty) ...[
                          section('عندك'),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final i in have) chip(i, p.limeTint, p.limeText),
                          ]),
                        ],
                        if (staples.isNotEmpty) ...[
                          section('اتأكد إنهم عندك'),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            for (final i in staples) chip(i, p.surface2, p.muted),
                          ]),
                        ],
                      ],
                    ),
            ),
            if (menu.dishes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: PrimaryCta(
                  label: next == null
                      ? 'طبخت كل المنيو 🎉'
                      : menu.cooked.isEmpty
                          ? 'ابدأ الطبخ: ${next.name}'
                          : 'كمّل: ${next.name}',
                  icon: Icons.soup_kitchen_outlined,
                  onTap: next == null ? null : () => context.push('/cook/${next.id}?menu=1'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuDishTile extends StatelessWidget {
  const _MenuDishTile({
    required this.index,
    required this.count,
    required this.dish,
    required this.course,
    required this.cooked,
    required this.onOpen,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });

  final int index;
  final int count;
  final Dish dish;
  final String? course;
  final bool cooked;
  final VoidCallback onOpen;
  final VoidCallback onRemove;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: p.border)),
          child: Row(
            children: [
              DishThumb(
                dish: dish,
                size: 60,
                overlay: cooked
                    ? const Icon(Icons.check_rounded, color: AppColors.white, size: 30)
                    : Text(arNum(index + 1),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dish.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: cooked ? p.muted : p.text,
                          decoration: cooked ? TextDecoration.lineThrough : null,
                        )),
                    Text(
                      [
                        if (course != null) course!,
                        '${arNum(dish.minutes)} د',
                        if (cooked) 'اتطبخت',
                      ].join(' · '),
                      style: TextStyle(fontSize: 13, color: p.muted),
                    ),
                  ],
                ),
              ),
              if (count > 1) ...[
                IconButton(
                  tooltip: 'قبلها',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.keyboard_arrow_up_rounded, color: index == 0 ? p.subtle : p.muted),
                  onPressed: index == 0 ? null : onUp,
                ),
                IconButton(
                  tooltip: 'بعدها',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.keyboard_arrow_down_rounded, color: index == count - 1 ? p.subtle : p.muted),
                  onPressed: index == count - 1 ? null : onDown,
                ),
              ],
              IconButton(
                tooltip: 'شيلها من المنيو',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, color: p.muted),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
