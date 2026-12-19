import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/battle_test_support.dart';
import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

WorldDefinition _world() => WorldDefinition(
  id: 'encounter_probe',
  bounds: WorldBounds.centered(width: 1200, height: 900),
  spawnPoint: const WorldPoint(x: 0, y: 0),
  displayName: 'Pathmere',
  objectiveLabel: 'Explore the village',
  enemyPlacements: <WorldEnemyPlacement>[
    WorldEnemyPlacement(
      id: 'node',
      enemyId: 'watercooler',
      position: const WorldPoint(x: 0, y: 0),
      hitboxSize: WorldSize(width: 36, height: 36),
      displayName: 'Watercooler',
    ),
  ],
);

Future<(ProviderContainer, GoRouter, List<GameCommand>)> _pumpScreen(
  WidgetTester tester,
) async {
  final resources = (await tester.runAsync(loadProtagonistResources))!;
  final turinResources = (await tester.runAsync(loadTurinResources))!;
  final eventBus = GameEventBus();
  final commandBus = GameCommandBus();
  final commands = <GameCommand>[];
  final subscription = commandBus.commands.listen(commands.add);
  addTearDown(() async {
    await subscription.cancel();
    await eventBus.dispose();
    await commandBus.dispose();
  });

  final router = GoRouter(
    initialLocation: AppRoutes.game,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.game,
        builder: (context, state) => const GameScreen(),
      ),
      GoRoute(
        path: AppRoutes.battle,
        builder: (context, state) => const BattleScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      worldDefinitionRepositoryProvider.overrideWithValue(
        _StubWorldDefinitionRepository(_world()),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        StubCharacterAnimationResourcesLoader([resources, turinResources]),
      ),
      gameEventBusProvider.overrideWithValue(eventBus),
      gameCommandBusProvider.overrideWithValue(commandBus),
      saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
      questDefinitionsProvider.overrideWith((ref) async => <QuestDefinition>[]),
      battleSoundtrackProvider.overrideWithValue(
        BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
      ),
      battleSequenceLoaderProvider.overrideWithValue(
        PendingBattleSequenceLoader(),
      ),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();

  return (container, router, commands);
}

/// Waits out the battle's closing curtain before the route pops.
Future<void> _settleBattleExit(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(BattleScreen.exitDuration);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void main() {
  testWidgets('winning removes the overworld enemy for the session', (
    tester,
  ) async {
    final (container, router, commands) = await _pumpScreen(tester);

    expect(find.byType(BattleScreen), findsOneWidget);
    expect(find.text('WATERCOOLER'), findsOneWidget);

    final controller = container.read(combatControllerProvider.notifier);
    controller.performMercy();
    controller.completeDodge(hitsTaken: 0);
    controller.performMercy();
    await tester.pump();
    await tester.pump();
    expect(find.text('SPARED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await _settleBattleExit(tester);

    expect(
      commands.whereType<ResolveOverworldEnemy>().toList(),
      contains(
        const ResolveOverworldEnemy(placementId: 'node', defeated: true),
      ),
    );
    expect(find.byType(BattleScreen), findsNothing);

    // The removed node must not re-open a battle on the next frames.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.byType(BattleScreen), findsNothing);
  });

  testWidgets('losing keeps the enemy and does not loop', (tester) async {
    final (container, router, commands) = await _pumpScreen(tester);

    expect(find.byType(BattleScreen), findsOneWidget);

    final controller = container.read(combatControllerProvider.notifier);
    controller.performBasicFight();
    controller.completeDodge(hitsTaken: 10);
    await tester.pump();
    await tester.pump();
    expect(find.text('DEFEATED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await _settleBattleExit(tester);

    expect(
      commands.whereType<ResolveOverworldEnemy>().toList(),
      contains(
        const ResolveOverworldEnemy(placementId: 'node', defeated: false),
      ),
    );
    expect(find.byType(BattleScreen), findsNothing);

    // Still overlapping, but re-armed on exit: no immediate re-trigger.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(BattleScreen), findsNothing);
    container.dispose();
  });
}
