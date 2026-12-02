import 'package:go_router/go_router.dart';

import '../features/account/history_screen.dart';
import '../features/account/login_screen.dart';
import '../features/ai/ai_screen.dart';
import '../features/cook/cook_screen.dart';
import '../features/home/home_screen.dart';
import '../features/menu/menu_screen.dart';
import '../features/recipe/recipe_screen.dart';
import '../features/swipe/swipe_screen.dart';

/// Flow: Home -> Suggestions (swipe) -> Recipe -> Cook mode.
final appRouter = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/suggestions',
      builder: (context, state) => const SwipeScreen(),
    ),
    GoRoute(
      path: '/ai',
      // /ai?open=1 = "اقترح عليّا على طول": no ingredients, AI picks for the meal and mood.
      // /ai?combo=1 = "اقترح منيو كامل": full meals of 2–3 dishes.
      builder: (context, state) => AiScreen(
        open: state.uri.queryParameters['open'] == '1',
        combo: state.uri.queryParameters['combo'] == '1',
      ),
    ),
    // Mobile-number login; ?next=/history opens "أكلاتي" afterwards.
    GoRoute(
      path: '/login',
      builder: (context, state) => LoginScreen(next: state.uri.queryParameters['next']),
    ),
    GoRoute(
      path: '/history',
      builder: (context, state) => const HistoryScreen(),
    ),
    GoRoute(
      path: '/recipe/:id',
      builder: (context, state) =>
          RecipeScreen(dishId: state.pathParameters['id']!),
    ),
    // ?menu=1: cooking "منيو النهارده" dish after dish.
    GoRoute(
      path: '/cook/:id',
      builder: (context, state) => CookScreen(
        dishId: state.pathParameters['id']!,
        menu: state.uri.queryParameters['menu'] == '1',
      ),
    ),
    GoRoute(
      path: '/menu',
      builder: (context, state) => const MenuScreen(),
    ),
  ],
);
