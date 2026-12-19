import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_routes.dart';
import '../../ui/screens/battle_screen.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/screens/home_screen.dart';
import '../../ui/screens/not_found_screen.dart';
import '../../ui/screens/online_hub_screen.dart';
import '../../ui/screens/opening_cutscene_screen.dart';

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
        path: AppRoutes.openingCutscene,
        name: AppRoutes.openingCutsceneName,
        builder: (context, state) => const OpeningCutsceneScreen(),
      ),
      GoRoute(
        path: AppRoutes.game,
        name: AppRoutes.gameName,
        builder: (context, state) => const GameScreen(),
      ),
      GoRoute(
        path: AppRoutes.battle,
        name: AppRoutes.battleName,
        // The battle brings its own black entrance curtain; a fade page keeps the
        // route change from sliding the overworld sideways underneath it.
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 260),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          child: const BattleScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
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
