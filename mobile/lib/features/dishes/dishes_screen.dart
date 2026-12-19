import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../data/dish_search.dart';
import '../../models/dish.dart';
import '../../state/menu_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/ask_ai.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// "كل الأكلات": every dish we have, to browse and pick from. Tap a photo for
/// the recipe, or + to add the dish to "منيو النهارده".
class DishesScreen extends ConsumerStatefulWidget {
  const DishesScreen({super.key, this.query = ''});

  /// Search to start with (from Home's "شوف كل النتايج").
  final String query;

  @override
  ConsumerState<DishesScreen> createState() => _DishesScreenState();
}

class _DishesScreenState extends ConsumerState<DishesScreen> {
  final _search = TextEditingController();

  /// Null = all.
  Meal? _meal;
  Mood? _mood;

  @override
  void initState() {
    super.initState();
    _search.text = widget.query;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
        _search.clear();
        _meal = null;
        _mood = null;
      });

  static String _count(int n) => switch (n) {
        1 => 'أكلة واحدة',
        2 => 'أكلتين',
        >= 3 && <= 10 => '${arNum(n)} أكلات',
        _ => '${arNum(n)} أكلة',
      };

  bool _fits(Dish d) => (_meal == null || d.meals.contains(_meal)) && (_mood == null || d.moods.contains(_mood));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final catalog = ref.watch(catalogProvider);
    final all = catalog.dishes;
    final menu = ref.watch(menuProvider);
    final query = _search.text.trim();
    // By name first, then dishes cooked with it ("فراخ"); forgiving small typos.
    final shown = query.isEmpty ? all.where(_fits).toList() : searchDishes(all.where(_fits), query, catalog);
    // Nothing by this name at all (not just the filters): offer to ask the AI.
    final unknown = query.isNotEmpty && shown.isEmpty && searchDishes(all, query, catalog).isEmpty;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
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
                        Text('كل الأكلات',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                        Text(_count(shown.length), style: TextStyle(fontSize: 14, color: p.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 52),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'دوّر بالأكلة أو مكون…',
                  prefixIcon: Icon(Icons.search_rounded, color: p.muted),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'امسح',
                          icon: Icon(Icons.close_rounded, color: p.muted),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Tap a chosen filter again to remove it.
            _FilterRow(children: [
              for (final m in Meal.values)
                SelectPill(
                  label: m.label,
                  icon: m.icon,
                  height: 40,
                  selected: _meal == m,
                  onTap: () => setState(() => _meal = _meal == m ? null : m),
                ),
              for (final m in Mood.values)
                SelectPill(
                  label: m.label,
                  icon: m.icon,
                  height: 40,
                  selected: _mood == m,
                  onTap: () => setState(() => _mood = _mood == m ? null : m),
                ),
            ]),
            const SizedBox(height: 10),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (unknown)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: AskAiForDish(query: query),
                            )
                          else
                            Text('مفيش أكلات بالاختيارات دي', style: TextStyle(fontSize: 16, color: p.muted)),
                          const SizedBox(height: 10),
                          TextButton(onPressed: _clear, child: const Text('وريني كل الأكلات')),
                        ],
                      ),
                    )
                  : GridView.builder(
                      // A new filter or search starts from the top.
                      key: ValueKey((_meal, _mood, query)),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 220,
                        mainAxisExtent: 190,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (context, i) =>
                          _DishTile(dish: shown[i], inMenu: menu.contains(shown[i].id)),
                    ),
            ),
            if (menu.dishes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: PrimaryCta(
                  compact: true,
                  label: 'منيو النهارده',
                  badge: arNum(menu.dishes.length),
                  icon: Icons.restaurant_menu_rounded,
                  onTap: () => context.push('/menu'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pills in one row you swipe sideways.
class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: children.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => children[i],
        ),
      );
}

class _DishTile extends ConsumerWidget {
  const _DishTile({required this.dish, required this.inMenu});

  final Dish dish;
  final bool inMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radius = BorderRadius.circular(20);
    final action = inMenu ? 'شيل ${dish.name} من المنيو' : 'أضف ${dish.name} لمنيو النهارده';
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            label: '${dish.name}، ${arNum(dish.minutes)} دقيقة',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => context.push('/recipe/${dish.id}'),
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
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dish.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16, height: 1.3, fontWeight: FontWeight.w800, color: AppColors.white)),
                        const SizedBox(height: 2),
                        Text('${arNum(dish.minutes)} د · ${dish.level}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: AppColors.onPhotoMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            top: 4,
            end: 4,
            child: IconButton(
              tooltip: action,
              // 48px to tap, smaller circle to see.
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: inMenu ? AppColors.cook : const Color(0xB30F1320),
                child: Icon(inMenu ? Icons.check_rounded : Icons.add_rounded, size: 21, color: AppColors.white),
              ),
              onPressed: () => ref.read(menuProvider.notifier).toggle(dish),
            ),
          ),
        ],
      ),
    );
  }
}
