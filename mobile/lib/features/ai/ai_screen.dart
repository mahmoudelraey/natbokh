import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../models/dish.dart';
import '../../state/ai_state.dart';
import '../../state/kitchen_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';

/// "اقتراحات ذكية": new recipes from the local AI model, based on what the
/// user has. Opening an AI dish uses the same recipe and cook screens.
class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key, this.open = false});

  /// "اقترح عليّا على طول": no ingredients, the AI chooses for the meal and mood.
  final bool open;

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen> {
  @override
  void initState() {
    super.initState();
    // Start right away; reuses the last answer if nothing changed.
    Future.microtask(() => ref.read(aiProvider.notifier).fetch(open: widget.open));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ai = ref.watch(aiProvider);
    final kitchen = ref.watch(kitchenProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.auto_awesome, size: 20, color: p.limeText),
                            const SizedBox(width: 6),
                            Text('اقتراحات ذكية',
                                style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: p.text)),
                          ],
                        ),
                        Text(
                          widget.open
                              ? '${kitchen.meal.label} · ${kitchen.mood.label} · من غير مكونات'
                              : '${kitchen.meal.label} · ${kitchen.mood.label} · ${arNum(kitchen.selected.length)} مكونات',
                          style: TextStyle(fontSize: 14, color: p.muted),
                        ),
                      ],
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'اقتراحات تانية',
                    size: 56,
                    onTap: ai.status == AiStatus.loading
                        ? null
                        : () => ref.read(aiProvider.notifier).fetch(force: true, open: widget.open),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ai.results.isNotEmpty
                    ? ListView.separated(
                        itemCount: ai.results.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, i) {
                          if (i == ai.results.length) {
                            return ai.status == AiStatus.loading && ai.pending > 0
                                ? const _StillThinking()
                                : const _Disclaimer();
                          }
                          final r = ai.results[i];
                          return _AiDishCard(
                            match: r.match,
                            tag: r.tag,
                            open: ai.open,
                            emoji: ref.watch(catalogProvider).emoji,
                            onTap: () => context.push('/recipe/${r.match.dish.id}'),
                          );
                        },
                      )
                    : switch (ai.status) {
                        AiStatus.error => _ErrorView(
                            message: ai.error ?? 'حصلت مشكلة',
                            onRetry: () => ref.read(aiProvider.notifier).fetch(force: true, open: widget.open),
                          ),
                        _ => const _Thinking(),
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      // Scrolls instead of overflowing on short windows.
      child: SingleChildScrollView(
       child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.lime,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: p.limeGlow, blurRadius: 40)],
            ),
            child: const Icon(Icons.auto_awesome, size: 44, color: AppColors.ink),
          ),
          const SizedBox(height: 26),
          Text('المساعد بيفكّر في وصفات من اللي عندك…',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text)),
          const SizedBox(height: 8),
          Text(
              'هنعرض أول اقتراحات توصل، والباقي هيتضاف تحتها',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.muted)),
          const SizedBox(height: 24),
          SizedBox(
            width: 160,
            child: LinearProgressIndicator(
              color: AppColors.lime,
              backgroundColor: p.surface2,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
       ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 52, color: p.muted),
          const SizedBox(height: 14),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, height: 1.5, color: p.text)),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('جرّب تاني'),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.text,
              side: BorderSide(color: p.borderStrong),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiDishCard extends StatelessWidget {
  const _AiDishCard({
    required this.match,
    required this.tag,
    required this.emoji,
    required this.onTap,
    this.open = false,
  });

  final DishMatch match;

  /// Asked without ingredients: list what the dish needs instead of "ناقصك".
  final bool open;

  /// "مجرَّبة" / "محفوظة", or null for a brand-new AI dish.
  final String? tag;
  final Map<String, String> emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dish = match.dish;
    return Material(
      color: dish.cardColor,
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              DishCardImage(dish: dish, size: 96),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xD916161A),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome, size: 14, color: AppColors.lime),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text('تطابق ${arNum(match.percent)}٪',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lime)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text('${tag != null ? '$tag · ' : ''}${arNum(dish.minutes)} د',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFFC4C4CA))),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(dish.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.white)),
                      Text(dish.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Color(0xFFC4C4CA))),
                      if (open) ...[
                        const SizedBox(height: 8),
                        Text(
                          'محتاج: ${dish.ingredients.map((i) => '${emoji[i.name] ?? ''}${i.name}').join('، ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Color(0xFFC4C4CA)),
                        ),
                      ] else if (match.missing.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'ناقصك: ${match.missing.map((m) => '${emoji[m] ?? ''}$m').join('، ')}',
                          style: const TextStyle(fontSize: 13, color: Color(0xFFFF9C80)),
                        ),
                      ],
                    ],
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

/// Shown under the first dishes while slower providers are still working.
class _StillThinking extends StatelessWidget {
  const _StillThinking();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.lime),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'لسه بنجهّز اقتراحات تانية… هتظهر هنا أول ما توصل',
              style: TextStyle(fontSize: 14, height: 1.4, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: p.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'الوصفات دي معمولة بالذكاء الاصطناعي. راجع المقادير وأوقات الطبخ قبل ما تبدأ.',
              style: TextStyle(fontSize: 13, height: 1.5, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}
