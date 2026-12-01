import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../services/api_client.dart';
import '../../state/history_state.dart';
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';

/// Entries the user just swiped away (until the list reloads from the server).
class _Hidden extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  void hide(int id) => state = {...state, id};
}

final _hiddenProvider = NotifierProvider<_Hidden, Set<int>>(_Hidden.new);

/// "أكلاتي": what the user cooked, by day, this week and last week.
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
              Row(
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
                        Text('أكلاتي',
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                        if (session != null)
                          Text(
                            session.name?.isNotEmpty == true
                                ? '${session.name} · ${session.displayPhone}'
                                : session.displayPhone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: p.muted),
                          ),
                      ],
                    ),
                  ),
                  _AccountMenu(enabled: session != null),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: session == null
                    ? _LoggedOut(onLogin: () => context.pushReplacement('/login?next=/history'))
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

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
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
    final color = dish?.cardColor ?? AppColors.lime;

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
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.restaurant_rounded, color: AppColors.white),
                ),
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
        Text('سجّل برقم موبايلك عشان تشوف أكلاتك', style: TextStyle(fontSize: 16, color: p.muted)),
        const SizedBox(height: 18),
        PrimaryCta(label: 'سجّل دخول', icon: Icons.login_rounded, onTap: onLogin),
      ],
    );
  }
}

/// ⋮ menu: log out, delete account.
class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({required this.enabled});

  final bool enabled;

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تمسح حسابك؟'),
        content: const Text('هنمسح رقمك وكل الأكلات اللي في سجلك. مش هينفع ترجّعهم.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('امسح', style: TextStyle(color: ctx.palette.coralText)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
      if (context.mounted) {
        showSoon(context, 'حسابك اتمسح');
        context.pop();
      }
    } catch (e) {
      if (context.mounted) showSoon(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!enabled) return const SizedBox(width: 52);
    return PopupMenuButton<String>(
      tooltip: 'الحساب',
      icon: Icon(Icons.more_vert_rounded, color: context.palette.text),
      onSelected: (v) async {
        if (v == 'logout') {
          await ref.read(sessionProvider.notifier).logout();
          if (context.mounted) context.pop();
        } else if (v == 'delete') {
          await _deleteAccount(context, ref);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'logout', child: Text('تسجيل خروج')),
        PopupMenuItem(value: 'delete', child: Text('امسح حسابي')),
      ],
    );
  }
}
