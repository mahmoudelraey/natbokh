import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../services/api_client.dart';
import '../../state/menu_state.dart';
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
            const SizedBox(height: 22),
            const _GroupTitle('المطبخ'),
            _Group(children: [
              _Item(
                icon: Icons.restaurant_menu_rounded,
                title: 'منيو النهارده',
                trailing: menuCount == 0 ? null : _CountBadge(menuCount),
                onTap: () => context.push('/menu'),
              ),
              _Item(
                icon: Icons.local_fire_department_rounded,
                title: 'الأكتر طبخاً النهارده',
                onTap: () => context.push('/trending'),
              ),
            ]),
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
                onTap: () => _open(
                  context,
                  Uri.parse('https://wa.me/?text=${Uri.encodeComponent('مش عارف تطبخ إيه النهارده؟ جرّب تطبيق نطبخ إيه 👨‍🍳\n$_storeUrl')}'),
                  'مش قادرين نفتح واتساب',
                ),
              ),
              _Item(
                icon: Icons.star_outline_rounded,
                title: 'قيّم التطبيق',
                onTap: () => _open(context, Uri.parse(_storeUrl), 'مش قادرين نفتح المتجر'),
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
            decoration: const BoxDecoration(color: AppColors.lime, shape: BoxShape.circle),
            child: Icon(s == null ? Icons.person_outline_rounded : Icons.person_rounded,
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
                  s == null ? 'سجّل برقم موبايلك عشان نحفظ وصفاتك' : s.displayPhone,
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
                backgroundColor: AppColors.lime,
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
              child: const Text('سجّل'),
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
