import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'services/ads.dart';
import 'services/meal_reminders.dart';
import 'services/timer_notifications.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // A tapped reminder opens its screen (the plan when dishes are planned).
  TimerNotifications.onOpen = (route) => route == '/' ? appRouter.go('/') : appRouter.push(route);
  runApp(const ProviderScope(child: NatbokhApp()));
  // Ads start in the background (consent message first, where required).
  Ads.init();
}

class NatbokhApp extends ConsumerWidget {
  const NatbokhApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Daily meal reminders follow the settings and the weekly plan.
    ref.watch(reminderSyncProvider);
    return MaterialApp.router(
      title: 'نطبخ إيه النهارده؟',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: appRouter,
      // Arabic first: every screen is laid out right-to-left automatically.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Status bar icons follow the theme.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
