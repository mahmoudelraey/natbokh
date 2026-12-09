import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/router.dart';
import '../models/dish.dart';
import '../services/api_client.dart';
import 'history_state.dart';
import 'menu_state.dart';
import 'session_state.dart';
import 'trending_state.dart';

enum SaveCookedResult { saved, notLoggedIn, failed }

/// The user cooked [dish] (finished cook mode, or skipped the steps because
/// they already know them): tick it in "منيو النهارده", count it on "الأكتر
/// طبخاً النهارده", and save it in "وصفاتي" for a logged-in user. Uses the container, so it still finishes after the
/// page closes.
Future<SaveCookedResult> saveCooked(ProviderContainer container, Dish dish) async {
  container.read(menuProvider.notifier).markCooked(dish.id);
  final session = container.read(sessionProvider);
  if (session == null) {
    // Still counts on "الأكتر طبخاً النهارده"; only "وصفاتي" needs a login.
    try {
      await container.read(apiClientProvider).recordAnonymousCook(dish);
      container.invalidate(trendingTodayProvider);
    } catch (_) {
      // Offline: just not counted.
    }
    return SaveCookedResult.notLoggedIn;
  }
  try {
    await container.read(apiClientProvider).recordCooked(session.token, dish);
    container.invalidate(historyProvider);
    container.invalidate(trendingTodayProvider);
    return SaveCookedResult.saved;
  } on UnauthorizedApiException {
    await container.read(sessionProvider.notifier).expired();
    return SaveCookedResult.notLoggedIn;
  } catch (_) {
    return SaveCookedResult.failed; // offline
  }
}

/// Not logged in: a hint with a shortcut to log in.
void showLoginToSave(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: const Text('سجّل برقم موبايلك عشان نحفظلك الأكلات اللي بتطبخها'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'سجّل', onPressed: () => appRouter.push('/login')),
    ));
}

/// Did the user already save [dishId] today (local time)?
bool cookedToday(List<CookedItem> history, String dishId, DateTime now) => history.any((c) =>
    c.dishId == dishId &&
    c.cookedAt.year == now.year &&
    c.cookedAt.month == now.month &&
    c.cookedAt.day == now.day);
