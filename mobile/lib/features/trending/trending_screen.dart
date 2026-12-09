import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../services/api_client.dart';
import '../../state/trending_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';
import '../../widgets/trending_meta.dart';

/// "الأكتر طبخاً النهارده" → المزيد: the whole list, most cooked first.
class TrendingScreen extends ConsumerWidget {
  const TrendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final trending = ref.watch(trendingTodayProvider);
    final items = trending.value ?? const <TrendingDish>[];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'رجوع',
                    size: 52,
                    onTap: () => context.pop(),
                  ),
                  Expanded(
                    child: Text('الأكتر طبخاً النهارده',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                  ),
                  const SizedBox(width: 52),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.green,
                  onRefresh: () => ref.refresh(trendingTodayProvider.future),
                  child: trending.isLoading && items.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: AppColors.green))
                      : items.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                const SizedBox(height: 120),
                                Icon(Icons.local_fire_department_outlined, size: 48, color: p.subtle),
                                const SizedBox(height: 12),
                                Text('لسه محدش طبخ النهارده… كن أول واحد!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 16, color: p.muted)),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, i) => _TrendingTile(item: items[i], rank: i + 1),
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendingTile extends StatelessWidget {
  const _TrendingTile({required this.item, required this.rank});

  final TrendingDish item;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dish = item.dish;
    final radius = BorderRadius.circular(22);
    return Material(
      color: p.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => context.push('/recipe/${dish.id}'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: radius, border: Border.all(color: p.border)),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(arNum(rank),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: rank <= 3 ? AppColors.green : p.muted,
                    )),
              ),
              const SizedBox(width: 8),
              DishCardImage(dish: dish, size: 56),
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
                    TrendingMeta(cooks: item.cooks, minutes: dish.minutes),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.subtle),
            ],
          ),
        ),
      ),
    );
  }
}
