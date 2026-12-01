import 'package:go_router/go_router.dart';

import '../features/account/history_screen.dart';
import '../features/account/login_screen.dart';
import '../features/ai/ai_screen.dart';
import '../features/cook/cook_screen.dart';
import '../features/home/home_screen.dart';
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
      builder: (context, state) =>
          AiScreen(open: state.uri.queryParameters['open'] == '1'),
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
    GoRoute(
      path: '/cook/:id',
      builder: (context, state) =>
          CookScreen(dishId: state.pathParameters['id']!),
    ),
  ],
);
