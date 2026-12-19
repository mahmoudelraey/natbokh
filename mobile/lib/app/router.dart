import 'package:go_router/go_router.dart';

import '../features/account/history_screen.dart';
import '../features/account/login_screen.dart';
import '../features/ai/ai_screen.dart';
import '../features/cook/cook_screen.dart';
import '../features/dishes/dishes_screen.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/home/home_screen.dart';
import '../features/menu/menu_screen.dart';
import '../features/plan/plan_screen.dart';
import '../features/more/more_screen.dart';
import '../features/recipe/recipe_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/swipe/swipe_screen.dart';
import '../features/trending/trending_screen.dart';
import 'main_shell.dart';

/// Tabs of the bottom navigation (open them with `context.go`).
const kTabRoutes = {'/', '/my-recipes', '/favorites', '/more'};

/// Flow: Home -> Suggestions (swipe) -> Recipe -> Cook mode.
/// The four tabs share a bottom navigation bar; every other page opens on top
/// of it, full screen.
final appRouter = GoRouter(
  // The logo first, while the dishes load.
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => MainShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        ]),
        // "وصفاتي": the dishes the user cooked (needs login).
        StatefulShellBranch(routes: [
          GoRoute(path: '/my-recipes', builder: (context, state) => const HistoryScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/favorites', builder: (context, state) => const FavoritesScreen()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/more', builder: (context, state) => const MoreScreen()),
        ]),
      ],
    ),
    // Old address of "أكلاتي".
    GoRoute(path: '/history', redirect: (context, state) => '/my-recipes'),
    GoRoute(
      path: '/suggestions',
      builder: (context, state) => const SwipeScreen(),
    ),
    GoRoute(
      path: '/ai',
      // /ai?open=1 = "اقترح عليّا على طول": no ingredients, AI picks for the meal and mood.
      // /ai?combo=1 = "اقترح منيو كامل": full meals of 2–3 dishes.
      // /ai?dish=كشك = the recipe of a dish the user searched for and we don't have.
      builder: (context, state) => AiScreen(
        open: state.uri.queryParameters['open'] == '1',
        combo: state.uri.queryParameters['combo'] == '1',
        dish: state.uri.queryParameters['dish']?.trim().isEmpty ?? true ? null : state.uri.queryParameters['dish']!.trim(),
      ),
    ),
    // Mobile-number login; ?next=/my-recipes opens "وصفاتي" afterwards.
    GoRoute(
      path: '/login',
      builder: (context, state) => LoginScreen(next: state.uri.queryParameters['next']),
    ),
    // "كل الأكلات": browse every dish and pick.
    GoRoute(
      path: '/dishes',
      // /dishes?q=فراخ opens with that search ("شوف كل النتايج" on Home).
      builder: (context, state) => DishesScreen(query: state.uri.queryParameters['q'] ?? ''),
    ),
    // "الأكتر طبخاً النهارده" → المزيد.
    GoRoute(
      path: '/trending',
      builder: (context, state) => const TrendingScreen(),
    ),
    // A shared dish link (https://<domain>/d/<id>) opened in the app.
    GoRoute(
      path: '/d/:id',
      redirect: (context, state) => '/recipe/${Uri.encodeComponent(state.pathParameters['id']!)}',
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
    // "خطة الأسبوع"; ?tab=shopping opens the shopping list.
    GoRoute(
      path: '/plan',
      builder: (context, state) => PlanScreen(shopping: state.uri.queryParameters['tab'] == 'shopping'),
    ),
  ],
);
