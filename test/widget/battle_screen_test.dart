import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

GoRouter _battleRouter() {
  return GoRouter(
    initialLocation: '/host',
    routes: <RouteBase>[
      GoRoute(
        path: '/host',
        builder: (context, state) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => context.push(AppRoutes.battle),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.battle,
        builder: (context, state) => const BattleScreen(),
      ),
    ],
  );
}

void main() {
  testWidgets('renders the HUD and returns after a defeat', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = _battleRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(BattleScreen), findsOneWidget);
    expect(find.text('CORRUPTED NODE'), findsOneWidget);
    expect(find.byKey(const Key('enemy-hp-bar')), findsOneWidget);
    expect(find.byKey(const Key('enemy-spare-bar')), findsOneWidget);
    expect(find.byKey(const Key('player-hp-bar')), findsOneWidget);
    expect(find.byKey(const Key('player-stamina-bar')), findsOneWidget);
    expect(find.byKey(const Key('battle-fight-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-skill-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-items-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-mercy-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-fight-button')));
    await tester.pump();
    expect(find.text('DODGE!'), findsOneWidget);

    container
        .read(combatControllerProvider.notifier)
        .completeDodge(hitsTaken: 10);
    await tester.pump();
    expect(find.text('DEFEATED'), findsOneWidget);
    expect(find.byKey(const Key('battle-return-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await tester.pump();
    expect(find.text('OPEN'), findsOneWidget);
  });

  testWidgets('mercy fills Spare and shows SPARED', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = _battleRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump();

    final controller = container.read(combatControllerProvider.notifier);
    controller.performMercy();
    controller.completeDodge(hitsTaken: 0);
    controller.performMercy();
    await tester.pump();

    expect(container.read(combatControllerProvider)?.phase, CombatPhase.spared);
    expect(find.text('SPARED'), findsOneWidget);
  });
}
