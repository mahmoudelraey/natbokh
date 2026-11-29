import 'package:go_router/go_router.dart';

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
      builder: (context, state) => const AiScreen(),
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
