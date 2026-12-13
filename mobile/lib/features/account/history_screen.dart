import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../services/api_client.dart';
import '../../state/history_state.dart';
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';
import '../../widgets/dish_image.dart';
import '../../services/meal_reminders.dart';

/// Entries the user just swiped away (until the list reloads from the server).
class _Hidden extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  void hide(int id) => state = {...state, id};
}

final _hiddenProvider = NotifierProvider<_Hidden, Set<int>>(_Hidden.new);

/// "وصفاتي" tab: what the user cooked, by day, this week and last week.
/// The account itself (log out, delete) is in the "المزيد" tab.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final session = ref.watch(sessionProvider);
    final history = ref.watch(historyProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('وصفاتي',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                    if (session != null)
                      Text('الأكلات اللي طبختها',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: p.muted)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: session == null
                    ? _LoggedOut(onLogin: () => context.push('/login?next=/my-recipes'))
                    : RefreshIndicator(
                        color: AppColors.green,
                        onRefresh: () => ref.refresh(historyProvider.future),
                        child: switch (history) {
                          AsyncData(:final value) => _HistoryList(items: value),
                          AsyncError(:final error) => _Message(
                              icon: Icons.wifi_off_rounded,
                              text: error is ApiException ? error.message : 'حصلت مشكلة، اسحب لتحت وجرّب تاني',
                            ),
                          _ => const Center(child: CircularProgressIndicator(color: AppColors.green)),
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryList extends ConsumerWidget {
  const _HistoryList({required this.items});

  final List<CookedItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final now = DateTime.now();
    final hidden = ref.watch(_hiddenProvider);
    final weeks = groupHistory([for (final i in items) if (!hidden.contains(i.id)) i], now);

    final shown = [for (final i in items) if (!hidden.contains(i.id)) i];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _StatsCard(
          thisWeek: weeks.first.count,
          lastWeek: weeks.length > 1 ? weeks[1].count : 0,
          streak: cookingStreak(shown, now),
          cookedToday: shown.any((i) => isSameDay(i.cookedAt.toLocal(), now)),
        ),
        const _ReminderOffer(),
        const SizedBox(height: 6),
        for (final week in weeks) ...[
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 10),
            child: Row(
              children: [
                Text(week.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
                const SizedBox(width: 8),
                if (week.count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(12)),
                    child: Text('${arNum(week.count)} ${week.count == 1 ? 'أكلة' : week.count == 2 ? 'أكلتين' : 'أكلات'}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  ),
              ],
            ),
          ),
          if (week.days.isEmpty)
            _EmptyWeek(thisWeek: week == weeks.first)
          else
            for (final day in week.days) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: Text(
                  '${dayLabel(day.date, now)} · ${arNum(day.date.day)}/${arNum(day.date.month)}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.muted),
                ),
              ),
              for (final item in day.items) ...[
                _CookedTile(item: item),
                const SizedBox(height: 10),
              ],
            ],
        ],
      ],
    );
  }
}

class _CookedTile extends ConsumerWidget {
  const _CookedTile({required this.item});

  final CookedItem item;

  String _time(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = '${t.minute < 10 ? arNum(0) : ''}${arNum(t.minute)}';
    return '${arNum(h)}:$m ${t.hour < 12 ? 'ص' : 'م'}';
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تشيل "${item.dishName}" من أكلاتك؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('شيلها')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final dish = item.dish;

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 22),
        decoration: BoxDecoration(color: p.coralTint, borderRadius: BorderRadius.circular(22)),
        child: Icon(Icons.delete_outline_rounded, color: p.coralText),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) async {
        // Hide it right away (a dismissed tile must leave the list in the same frame).
        ref.read(_hiddenProvider.notifier).hide(item.id);
        final session = ref.read(sessionProvider);
        if (session == null) return;
        try {
          await ref.read(apiClientProvider).deleteCooked(session.token, item.id);
        } catch (e) {
          if (context.mounted) showSoon(context, e.toString());
        }
        ref.invalidate(historyProvider);
      },
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: dish == null
              ? () => showSoon(context, 'الوصفة دي مش متاحة دلوقتي')
              : () => context.push('/recipe/${item.dishId}'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                DishThumb(dish: dish, size: 60),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.dishName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
                      Text(
                        [
                          'طبختها ${_time(item.cookedAt)}',
                          if (dish != null) '${arNum(dish.minutes)} د',
                        ].join(' · '),
                        style: TextStyle(fontSize: 13, color: p.muted),
                      ),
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

class _EmptyWeek extends StatelessWidget {
  const _EmptyWeek({required this.thisWeek});

  final bool thisWeek;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Text(
        thisWeek
            ? 'لسه مطبختش حاجة الأسبوع ده. لما تخلّص وصفة لآخر خطوة هتلاقيها هنا 🍳'
            : 'مفيش أكلات الأسبوع اللي فات.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, height: 1.5, color: p.muted),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // ListView so pull-to-refresh still works.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Icon(icon, size: 48, color: p.subtle),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: p.muted)),
      ],
    );
  }
}

class _LoggedOut extends StatelessWidget {
  const _LoggedOut({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline_rounded, size: 48, color: p.subtle),
        const SizedBox(height: 12),
        Text('ادخل بحساب جوجل عشان تشوف أكلاتك', style: TextStyle(fontSize: 16, color: p.muted)),
        const SizedBox(height: 18),
        PrimaryCta(label: 'سجّل دخول', icon: Icons.login_rounded, onTap: onLogin),
      ],
    );
  }
}

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "طبخت ٥ مرات الأسبوع ده" and the days-in-a-row streak, at the top of وصفاتي.
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.thisWeek,
    required this.lastWeek,
    required this.streak,
    required this.cookedToday,
  });

  final int thisWeek;
  final int lastWeek;
  final int streak;
  final bool cookedToday;

  static String _times(int n) => n == 1 ? 'مرة' : n == 2 ? 'مرتين' : '${arNum(n)} مرات';
  static String _days(int n) => n == 1 ? 'يوم' : n == 2 ? 'يومين' : '${arNum(n)} أيام';

  String get _note {
    if (thisWeek == 0 && lastWeek == 0) return 'اطبخ أول أكلة وابدأ العدّ 👨‍🍳';
    if (streak >= 2 && !cookedToday) return 'اطبخ النهارده عشان متقطعش السلسلة 🔥';
    if (thisWeek > lastWeek && lastWeek > 0) {
      return 'أكتر من الأسبوع اللي فات بـ${_times(thisWeek - lastWeek)} 👏';
    }
    if (thisWeek == 0) return 'الأسبوع اللي فات طبخت ${_times(lastWeek)}، يلا نكمّل';
    return 'كمّل كده، بالهنا والشفا 😋';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget stat(String value, String label, IconData icon, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(color: p.surface2, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Icon(icon, color: color, size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return Semantics(
      container: true,
      label: 'طبخت ${_times(thisWeek)} الأسبوع ده، و${_days(streak)} ورا بعض',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.border),
          boxShadow: p.shadow,
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(thisWeek == 0 ? 'لسه مطبختش الأسبوع ده' : 'طبخت ${_times(thisWeek)} الأسبوع ده',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 2),
              Text(_note, style: TextStyle(fontSize: 14, color: p.muted)),
              const SizedBox(height: 12),
              Row(
                children: [
                  stat(arNum(thisWeek), 'الأسبوع ده', Icons.restaurant_rounded, p.accent2),
                  const SizedBox(width: 10),
                  stat(streak == 0 ? '٠' : _days(streak), 'ورا بعض', Icons.local_fire_department_rounded,
                      streak == 0 ? p.faint : AppColors.amber),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "فكّرني كل يوم": offered once under the count, until turned on or closed.
class _ReminderOffer extends ConsumerWidget {
  const _ReminderOffer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(remindersProvider);
    if (!r.loaded || r.enabled || r.offerDismissed) return const SizedBox.shrink();
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: p.limeTint,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: p.limeText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'نفكّرك كل يوم الساعة ${reminderTimeLabel(r.lunch)} و${reminderTimeLabel(r.dinner)}؟',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.limeText),
              ),
            ),
            TextButton(
              onPressed: () async {
                await ref.read(remindersProvider.notifier).setEnabled(true);
                if (context.mounted) showSoon(context, 'تمام، هنفكّرك 🔔 تقدر تغيّر المواعيد من المزيد');
              },
              child: const Text('فكّرني'),
            ),
            IconButton(
              tooltip: 'لأ شكرًا',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close_rounded, size: 20, color: p.limeText),
              onPressed: () => ref.read(remindersProvider.notifier).dismissOffer(),
            ),
          ],
        ),
      ),
    );
  }
}
