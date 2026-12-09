import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:echoes_of_logic/ui/widgets/battle_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/battle_test_support.dart';
import '../support/character_animation_test_support.dart';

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

Future<(ProviderContainer, RecordingLoopingTrackPlayer)> _pumpBattle(
  WidgetTester tester,
) async {
  final player = RecordingLoopingTrackPlayer();
  final container = ProviderContainer(
    overrides: [
      battleSoundtrackProvider.overrideWithValue(
        BattleSoundtrack(player: player),
      ),
      battleSequenceLoaderProvider.overrideWithValue(
        PendingBattleSequenceLoader(),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        PendingCharacterAnimationResourcesLoader(),
      ),
    ],
  );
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

  return (container, player);
}

Future<void> _settleReturn(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(BattleScreen.exitDuration);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void main() {
  testWidgets('renders the pixel HUD, plays music and returns after a defeat', (
    tester,
  ) async {
    final (container, player) = await _pumpBattle(tester);

    expect(find.byType(BattleScreen), findsOneWidget);
    expect(find.text('WATERCOOLER'), findsOneWidget);
    expect(find.byKey(const Key('enemy-hp-bar')), findsOneWidget);
    expect(find.byKey(const Key('enemy-spare-bar')), findsOneWidget);
    expect(find.byKey(const Key('player-hp-bar')), findsOneWidget);
    expect(find.byKey(const Key('player-stamina-bar')), findsOneWidget);
    expect(find.byKey(const Key('battle-fight-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-skill-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-items-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-mercy-button')), findsOneWidget);
    expect(player.playCalls, 1, reason: 'battle music starts on entry');

    await tester.tap(find.byKey(const Key('battle-fight-button')));
    await tester.pump();
    expect(find.text('DODGE!'), findsOneWidget);
    expect(
      find.byKey(const Key('battle-fight-button')),
      findsNothing,
      reason: 'the command interface leaves during the enemy turn',
    );

    container
        .read(combatControllerProvider.notifier)
        .completeDodge(hitsTaken: 10);
    await tester.pump();
    expect(find.text('DEFEATED'), findsOneWidget);
    expect(find.byKey(const Key('battle-return-button')), findsOneWidget);
    expect(player.stopCalls, 0, reason: 'music runs through the result');

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await _settleReturn(tester);

    expect(find.text('OPEN'), findsOneWidget);
    expect(player.stopCalls, 1, reason: 'music stops when the battle ends');
  });

  testWidgets('entry reuses the preloaded protagonist without reloading it', (
    tester,
  ) async {
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    addTearDown(resources.dispose);
    final loader = StubCharacterAnimationResourcesLoader([
      resources,
      resources,
    ]);

    final container = ProviderContainer(
      overrides: [
        battleSoundtrackProvider.overrideWithValue(
          BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
        ),
        battleSequenceLoaderProvider.overrideWithValue(
          PendingBattleSequenceLoader(),
        ),
        characterAnimationResourcesLoaderProvider.overrideWithValue(loader),
      ],
    );
    addTearDown(container.dispose);
    container.read(guardianRecruitedProvider.notifier).setRecruited(true);

    // Exactly what app launch does: decode the protagonist once, up front.
    await tester.runAsync(
      () => container
          .read(characterAnimationResourcesCacheProvider)
          .load('protagonist'),
    );
    await tester.runAsync(
      () => container
          .read(characterAnimationResourcesCacheProvider)
          .load('guardian'),
    );
    expect(loader.calls, 2);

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

    // Entering the battle decodes nothing: the stage already has the art and
    // hands it to the combatants on the first frames.
    expect(loader.calls, 2);
    final combatants = tester.widget<BattleCombatants>(
      find.byType(BattleCombatants),
    );
    expect(combatants.protagonist, isNotNull);
    expect(combatants.protagonist!.isDisposed, isFalse);
    expect(combatants.guardian, isNotNull);
    expect(combatants.guardian!.isDisposed, isFalse);
  });

  testWidgets('mercy fills Spare and shows SPARED', (tester) async {
    final (container, player) = await _pumpBattle(tester);

    final controller = container.read(combatControllerProvider.notifier);
    controller.performMercy();
    controller.completeDodge(hitsTaken: 0);
    controller.performMercy();
    await tester.pump();

    expect(container.read(combatControllerProvider)?.phase, CombatPhase.spared);
    expect(find.text('SPARED'), findsOneWidget);
    expect(player.stopCalls, 0);

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await _settleReturn(tester);

    expect(find.text('OPEN'), findsOneWidget);
    expect(player.stopCalls, 1);
  });
}
