import 'package:go_router/go_router.dart';

import '../../core/constants/app_routes.dart';
import '../../ui/screens/battle_screen.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/screens/home_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/online_hub_screen.dart';

/// Builds the application navigation graph.
///
/// Kept free of Riverpod so the router can be constructed in tests without a
/// provider container. Redirects, guards and observers belong here as the app
/// grows.
GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.home,
        name: AppRoutes.homeName,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.game,
        name: AppRoutes.gameName,
        builder: (context, state) => const GameScreen(),
      ),
      GoRoute(
        path: AppRoutes.battle,
        name: AppRoutes.battleName,
        builder: (context, state) => const BattleScreen(),
      ),
      GoRoute(
        path: AppRoutes.online,
        name: AppRoutes.onlineName,
        builder: (context, state) => const OnlineHubScreen(),
      ),
    ],
    errorBuilder: (context, state) =>
        NotFoundScreen(location: state.uri.toString()),
  );
}
