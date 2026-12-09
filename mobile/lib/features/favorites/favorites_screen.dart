import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../models/dish.dart';
import '../../state/favorites_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// "المفضلة" tab: the dishes the user hearted on the recipe page.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 52,
                child: Center(
                  child: Text('المفضلة',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: favorites.isEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.favorite_border_rounded, size: 52, color: p.subtle),
                          const SizedBox(height: 12),
                          Text('لسه مفيش أكلات في المفضلة',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                          const SizedBox(height: 6),
                          Text('دوس على ♡ في أي وصفة عشان تلاقيها هنا بسرعة',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, color: p.muted)),
                          const SizedBox(height: 18),
                          PrimaryCta(
                            label: 'دوّر على أكلة',
                            icon: Icons.search_rounded,
                            onTap: () => context.go('/'),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: favorites.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _FavoriteTile(dish: favorites[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteTile extends ConsumerWidget {
  const _FavoriteTile({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final radius = BorderRadius.circular(22);
    return Material(
      color: p.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => context.push('/recipe/${dish.id}'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
          child: Row(
            children: [
              DishCardImage(dish: dish, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dish.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 2),
                    Text('${arNum(dish.minutes)} د · ${dish.level}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.muted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'شيلها من المفضلة',
                icon: Icon(Icons.favorite_rounded, color: p.coralText),
                onPressed: () {
                  ref.read(favoritesProvider.notifier).remove(dish.id);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text('اتشالت "${dish.name}" من المفضلة'),
                      action: SnackBarAction(
                        label: 'رجّعها',
                        textColor: AppColors.lime,
                        onPressed: () => ref.read(favoritesProvider.notifier).toggle(dish),
                      ),
                    ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
