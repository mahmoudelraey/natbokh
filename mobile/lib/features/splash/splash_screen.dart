import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../data/catalog.dart';
import '../../state/trending_state.dart';
import '../../services/timer_notifications.dart';

/// First screen at every start: the logo on the warm kitchen color while the
/// dishes and "الأكتر طبخاً النهارده" load in the background, then Home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// Always shown at least this long, so it never just flickers.
  static const minTime = Duration(milliseconds: 1600);

  /// Never longer than this, even on a slow or missing connection (the app works offline).
  static const maxTime = Duration(milliseconds: 3500);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  bool _left = false;

  @override
  void initState() {
    super.initState();
    // Start loading now, so Home opens with everything ready.
    ref.read(catalogProvider);
    ref.read(trendingTodayProvider);
    _waitThenGo();
  }

  Future<void> _waitThenGo() async {
    final started = DateTime.now();
    final loaded = Completer<void>();
    final sub = ref.listenManual(catalogProvider, (_, c) {
      if (c.fromServer && !loaded.isCompleted) loaded.complete();
    }, fireImmediately: true);
    await Future.any([loaded.future, Future<void>.delayed(SplashScreen.maxTime)]);
    sub.close();
    final rest = SplashScreen.minTime - DateTime.now().difference(started);
    if (rest > Duration.zero) await Future<void>.delayed(rest);
    await TimerNotifications.ready(); // learns whether a reminder opened the app
    _goHome();
  }

  void _goHome() {
    if (!mounted || _left) return;
    _left = true;
    context.go('/');
    // Opened from a meal reminder about planned dishes: show the plan.
    final route = TimerNotifications.launchRoute;
    TimerNotifications.launchRoute = null;
    if (route != null && route != '/') context.push(route);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fade = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    final scale = Tween(begin: 0.86, end: 1.0).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutBack));
    return Scaffold(
      backgroundColor: p.isDark ? p.bg : const Color(0xFFFFF8EC),
      body: GestureDetector(
        // A tap skips the wait.
        behavior: HitTestBehavior.opaque,
        onTap: _goHome,
        child: SafeArea(
          child: Column(
            // Full width, so the logo and spinner sit in the middle.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 3),
              FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: scale,
                  child: Center(
                    child: Image.asset('assets/images/logo_full.png', width: 230, height: 230, fit: BoxFit.contain),
                  ),
                ),
              ),
              const Spacer(flex: 3),
              const Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.green),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
