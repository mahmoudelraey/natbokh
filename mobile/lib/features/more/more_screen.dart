import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../services/api_client.dart';
import '../../services/app_review.dart';
import '../../services/google_auth.dart';
import '../account/login_screen.dart' show GoogleButton;
import '../../state/menu_state.dart';
import '../../state/plan_state.dart';
import '../../services/meal_reminders.dart';
import '../../services/timer_notifications.dart';
import '../../models/dish.dart';
import '../../state/session_state.dart';
import '../../utils/arabic.dart';
import '../../widgets/common.dart';

/// Play Store page, used by "شارك التطبيق".
const _storeUrl = 'https://play.google.com/store/apps/details?id=sa.natbokh.natbokh_eh';

/// "المزيد" tab: the account, shortcuts, appearance and app info.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _open(BuildContext context, Uri uri, String error) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSoon(context, error);
  }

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
      if (context.mounted) showSoon(context, 'حسابك اتمسح');
    } catch (e) {
      if (context.mounted) showSoon(context, e.toString());
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجّل خروج؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اخرج')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(sessionProvider.notifier).logout();
    if (context.mounted) showSoon(context, 'سجّلت خروج');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final session = ref.watch(sessionProvider);
    final menuCount = ref.watch(menuProvider).dishes.length;
    final planCount = ref.watch(planProvider).entries.length;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          children: [
            SizedBox(
              height: 52,
              child: Center(
                child: Text('المزيد',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
              ),
            ),
            const SizedBox(height: 14),
            _AccountCard(
              session: session,
              onLogin: () => context.push('/login'),
            ),
            if (session != null && session.needsGoogle) ...[
              const SizedBox(height: 12),
              const _LinkGoogleCard(),
            ],
            const SizedBox(height: 22),
            const _GroupTitle('المطبخ'),
            _Group(children: [
              _Item(
                icon: Icons.menu_book_rounded,
                title: 'كل الأكلات',
                onTap: () => context.push('/dishes'),
              ),
              _Item(
                icon: Icons.restaurant_menu_rounded,
                title: 'منيو النهارده',
                trailing: menuCount == 0 ? null : _CountBadge(menuCount),
                onTap: () => context.push('/menu'),
              ),
              _Item(
                icon: Icons.calendar_month_rounded,
                title: 'خطة الأسبوع',
                trailing: planCount == 0 ? null : _CountBadge(planCount),
                onTap: () => context.push('/plan'),
              ),
              _Item(
                icon: Icons.local_fire_department_rounded,
                title: 'الأكتر طبخاً النهارده',
                onTap: () => context.push('/trending'),
              ),
            ]),
            const SizedBox(height: 22),
            const _GroupTitle('تذكير الأكل'),
            const _RemindersGroup(),
            const SizedBox(height: 22),
            const _GroupTitle('الشكل'),
            _Group(children: [
              _Item(
                icon: dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                title: 'الوضع الداكن',
                trailing: Switch(
                  value: dark,
                  activeThumbColor: AppColors.ink,
                  activeTrackColor: AppColors.lime,
                  onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness),
                ),
                onTap: () => ref.read(themeModeProvider.notifier).toggle(Theme.of(context).brightness),
              ),
            ]),
            const SizedBox(height: 22),
            const _GroupTitle('عن التطبيق'),
            _Group(children: [
              _Item(
                icon: Icons.share_rounded,
                title: 'شارك التطبيق مع صحابك',
                onTap: () => SharePlus.instance.share(ShareParams(
                  text: 'مش عارف تطبخ إيه النهارده؟ جرّب تطبيق نطبخ إيه 👨‍🍳\n$_storeUrl',
                )),
              ),
              _Item(
                icon: Icons.star_outline_rounded,
                title: 'قيّم التطبيق',
                onTap: () async {
                  if (await AppReview.openStore()) return;
                  if (context.mounted) _open(context, Uri.parse(_storeUrl), 'مش قادرين نفتح المتجر');
                },
              ),
              _Item(
                icon: Icons.privacy_tip_outlined,
                title: 'سياسة الخصوصية',
                onTap: () => _open(context, Uri.parse('$kApiBaseUrl/privacy'), 'مش قادرين نفتح الصفحة'),
              ),
            ]),
            if (session != null) ...[
              const SizedBox(height: 22),
              const _GroupTitle('الحساب'),
              _Group(children: [
                _Item(
                  icon: Icons.logout_rounded,
                  title: 'تسجيل خروج',
                  onTap: () => _logout(context, ref),
                ),
                _Item(
                  icon: Icons.delete_outline_rounded,
                  title: 'امسح حسابي',
                  danger: true,
                  onTap: () => _deleteAccount(context, ref),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.session, required this.onLogin});

  final Session? session;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = session;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
            child: s?.photoUrl != null
                ? Image.network(
                    s!.photoUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) =>
                        const Icon(Icons.person_rounded, color: AppColors.ink, size: 28),
                  )
                : Icon(s == null ? Icons.person_outline_rounded : Icons.person_rounded,
                    color: AppColors.ink, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s == null ? 'مش مسجّل' : (s.name?.isNotEmpty == true ? s.name! : 'أهلاً بيك'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text),
                ),
                Text(
                  s == null ? 'ادخل بحساب جوجل عشان نحفظ وصفاتك' : s.contact,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: p.muted),
                ),
              ],
            ),
          ),
          if (s == null)
            FilledButton(
              onPressed: onLogin,
              style: FilledButton.styleFrom(
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
              child: const Text('سجّل'),
            ),
        ],
      ),
    );
  }
}

/// Old mobile-number account: one tap moves it (and its history) to Google.
class _LinkGoogleCard extends ConsumerStatefulWidget {
  const _LinkGoogleCard();

  @override
  ConsumerState<_LinkGoogleCard> createState() => _LinkGoogleCardState();
}

class _LinkGoogleCardState extends ConsumerState<_LinkGoogleCard> {
  bool _busy = false;

  Future<void> _link() async {
    setState(() => _busy = true);
    try {
      final ok = await ref.read(sessionProvider.notifier).loginWithGoogle();
      if (ok && mounted) showSoon(context, 'تمام، حسابك بقى على جوجل ووصفاتك زي ما هي');
    } catch (e) {
      if (mounted) showSoon(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.accent2.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('اربط حسابك بجوجل',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 4),
          Text('الدخول برقم الموبايل اتقفل. اربط حسابك بجوجل مرة واحدة عشان وصفاتك تفضل معاك.',
              style: TextStyle(fontSize: 14, height: 1.5, color: p.muted)),
          const SizedBox(height: 12),
          GoogleButton(
            busy: _busy,
            label: 'اربط بحساب جوجل',
            onTap: GoogleAuth.supported ? _link : null,
          ),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
        child: Text(text,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.palette.muted)),
      );
}

/// Rows in one rounded card, with thin lines between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.border, indent: 56),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = danger ? p.coralText : p.text;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Icon(icon, size: 24, color: color),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
                ),
                trailing ?? Icon(Icons.chevron_left_rounded, color: p.subtle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(10)),
            child: Text(arNum(count),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.white)),
          ),
          Icon(Icons.chevron_left_rounded, color: context.palette.subtle),
        ],
      );
}

/// On/off and the lunch and dinner times of the daily reminder.
class _RemindersGroup extends ConsumerWidget {
  const _RemindersGroup();

  Future<void> _pick(BuildContext context, WidgetRef ref, Meal meal, TimeOfDay current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      helpText: meal == Meal.dinner ? 'وقت تذكير العشا' : 'وقت تذكير الغدا',
    );
    if (picked != null) await ref.read(remindersProvider.notifier).setTime(meal, picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final r = ref.watch(remindersProvider);
    void toggle() {
      if (!TimerNotifications.supported && !r.enabled) {
        showSoon(context, 'التذكير بيشتغل على الموبايل بس');
      }
      ref.read(remindersProvider.notifier).setEnabled(!r.enabled);
    }

    Widget time(Meal meal, TimeOfDay t) => _Item(
          icon: meal.icon,
          title: meal == Meal.dinner ? 'العشا' : 'الغدا',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(reminderTimeLabel(t),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.limeText)),
              Icon(Icons.chevron_left_rounded, color: p.subtle),
            ],
          ),
          onTap: () => _pick(context, ref, meal, t),
        );

    return _Group(children: [
      _Item(
        icon: r.enabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
        title: 'فكّرني كل يوم',
        trailing: Switch(
          value: r.enabled,
          activeThumbColor: AppColors.ink,
          activeTrackColor: AppColors.lime,
          onChanged: (_) => toggle(),
        ),
        onTap: toggle,
      ),
      if (r.enabled) ...[
        time(Meal.lunch, r.lunch),
        time(Meal.dinner, r.dinner),
      ],
    ]);
  }
}
