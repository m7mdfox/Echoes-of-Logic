import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/battle_test_support.dart';
import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

class _BossWorldRepository implements WorldDefinitionRepository {
  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      _bossWorld();
}

WorldDefinition _bossWorld() => WorldDefinition(
  id: 'pathmere_village_2',
  bounds: WorldBounds.centered(width: 1600, height: 1200),
  spawnPoint: const WorldPoint(x: 720, y: 0),
  displayName: 'Pathmere',
  objectiveLabel: 'Explore the village',
  enemyPlacements: <WorldEnemyPlacement>[
    WorldEnemyPlacement(
      id: 'village_2_far_left_boss',
      enemyId: 'pathmere_boss',
      position: const WorldPoint(x: -735, y: 0),
      hitboxSize: WorldSize(width: 56, height: 64),
      displayName: 'Axiom Warden',
    ),
  ],
);

Future<(ProviderContainer, GoRouter)> _pumpScreen(WidgetTester tester) async {
  final resources = (await tester.runAsync(loadProtagonistResources))!;
  final turinResources = (await tester.runAsync(loadTurinResources))!;
  final asterResources = (await tester.runAsync(loadAsterResources))!;
  final niaResources = (await tester.runAsync(loadNiaResources))!;
  final guardianResources = (await tester.runAsync(loadGuardianResources))!;
  final eventBus = GameEventBus();
  final commandBus = GameCommandBus();
  addTearDown(() async {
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
        _BossWorldRepository(),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        StubCharacterAnimationResourcesLoader(<CharacterAnimationResources>[
          resources,
          turinResources,
          asterResources,
          niaResources,
          guardianResources,
        ]),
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

  // Spawn on the boss's contact footprint so the first engine update reports
  // the far-left encounter without needing a long simulated walk.
  container
      .read(pendingRestoreProvider.notifier)
      .set(
        GameSaveSnapshot(
          schemaVersion: 3,
          slotId: 'primary',
          regionId: 'pathmere_village_2',
          playerX: -735,
          playerY: 0,
          updatedAtUtc: DateTime.utc(2026, 12, 9),
        ),
      );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  for (var i = 0; i < 12 && find.byType(BattleScreen).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }

  return (container, router);
}

void main() {
  testWidgets('reaching the far-left boss emits the boss encounter', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: _bossWorld(),
      initialPlayerPosition: const WorldPoint(x: -650, y: 0),
    );

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final player = game.world.children.whereType<PlayerComponent>().single;
    player.position.setValues(-735, 0);
    game.update(0);
    await tester.pump();

    final triggered = events.whereType<EnemyEncounterTriggered>().toList();
    expect(triggered, hasLength(1));
    expect(triggered.single.placementId, 'village_2_far_left_boss');
    expect(triggered.single.enemyId, 'pathmere_boss');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('the boss encounter opens the boss battle UI and ACT menu', (
    tester,
  ) async {
    final (container, _) = await _pumpScreen(tester);

    expect(find.byType(BattleScreen), findsOneWidget);
    expect(find.text('AXIOM WARDEN'), findsOneWidget);
    expect(find.byKey(const Key('battle-act-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-skill-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-act-button')));
    await tester.pump();
    expect(
      find.byKey(const Key('battle-choice-analyze_axiom')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('battle-choice-analyze_axiom')));
    await tester.pump();

    final state = container.read(combatControllerProvider);
    expect(state?.enemyStats.spare, 35);
    expect(state?.phase, CombatPhase.enemyDodge);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
