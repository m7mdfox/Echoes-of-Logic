import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_status.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/services/audio/boss_soundtrack.dart';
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

QuestDefinition _chapterOne() => QuestDefinition(
  id: 'pathmere_chapter_1',
  displayName: 'Pathmere',
  steps: <QuestStep>[
    QuestStep(id: 'read_welcome_sign', objective: 'Explore the village'),
    QuestStep(id: 'talk_to_aster', objective: 'Speak with Aster'),
    QuestStep(id: 'talk_to_nia', objective: 'Speak with Nia'),
    QuestStep(
      id: 'defeat_axiom_warden',
      objective: 'Stabilize or defeat the Axiom Warden at West Pathmere',
    ),
  ],
);

Future<ProviderContainer> _pumpScreen(WidgetTester tester) async {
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
      questDefinitionsProvider.overrideWith(
        (ref) async => <QuestDefinition>[_chapterOne()],
      ),
      battleSoundtrackProvider.overrideWithValue(
        BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
      ),
      bossSoundtrackProvider.overrideWithValue(
        BossSoundtrack(player: RecordingLoopingTrackPlayer()),
      ),
      battleSequenceLoaderProvider.overrideWithValue(
        PendingBattleSequenceLoader(),
      ),
    ],
  );
  addTearDown(container.dispose);

  // Spawn on the boss's contact footprint so the first engine update reports
  // the far-left encounter without needing a long simulated walk. The restored
  // quest progress already stands on the boss objective.
  container
      .read(pendingRestoreProvider.notifier)
      .set(
        GameSaveSnapshot(
          schemaVersion: 4,
          slotId: 'primary',
          regionId: 'pathmere_village_2',
          playerX: -735,
          playerY: 0,
          quests: <SaveQuestEntry>[
            SaveQuestEntry(
              questId: 'pathmere_chapter_1',
              status: 'active',
              stepIndex: 3,
            ),
          ],
          updatedAtUtc: DateTime.utc(2026, 12, 9),
        ),
      );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  for (var i = 0; i < 20; i++) {
    if (container.read(dialogueControllerProvider).value != null) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  return container;
}

Future<void> _finishBossDialogue(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final session = container.read(dialogueControllerProvider).value;
  expect(session, isNotNull);
  expect(session!.sequence.id, 'axiom_warden_intro');
  expect(session.sequence.speaker, 'Turin');
  expect(
    session.sequence.lines.any(
      (line) => line.contains('ERROR // ROUTE_INTEGRITY_COMPROMISED'),
    ),
    isTrue,
  );

  for (var i = 0; i < 10; i++) {
    if (container.read(dialogueControllerProvider).value == null) {
      break;
    }
    container.read(dialogueControllerProvider.notifier).advance();
    await tester.pump();
  }
  for (var i = 0; i < 12 && find.byType(BattleScreen).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settleBattleExit(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(BattleScreen.exitDuration);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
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

  testWidgets('boss intro plays first and sparing completes the quest', (
    tester,
  ) async {
    final container = await _pumpScreen(tester);
    expect(find.byType(BattleScreen), findsNothing);

    await _finishBossDialogue(tester, container);

    expect(find.byType(BattleScreen), findsOneWidget);
    expect(find.text('AXIOM WARDEN'), findsOneWidget);
    // The command row holds only FIGHT, SKILL, ITEMS and MERCY.
    expect(find.byKey(const Key('battle-act-button')), findsNothing);
    expect(find.byKey(const Key('battle-fight-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-skill-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-items-button')), findsOneWidget);
    expect(find.byKey(const Key('battle-mercy-button')), findsOneWidget);

    // The boss is spared by filling the Spare Bar with MERCY.
    final controller = container.read(combatControllerProvider.notifier);
    for (var mercy = 0; mercy < 2; mercy++) {
      await tester.tap(find.byKey(const Key('battle-mercy-button')));
      await tester.pump();
      controller.completeDodge(hitsTaken: 0);
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('battle-mercy-button')));
    await tester.pump();
    expect(find.text('SPARED'), findsOneWidget);

    await tester.tap(find.byKey(const Key('battle-return-button')));
    await _settleBattleExit(tester);

    expect(find.byType(BattleScreen), findsNothing);
    expect(
      container.read(defeatedEnemyPlacementIdsProvider),
      contains('village_2_far_left_boss'),
    );
    final progress = container
        .read(questControllerProvider)
        .progressFor('pathmere_chapter_1');
    expect(progress?.status, QuestStatus.completed);
    expect(
      container.read(questControllerProvider).activeObjectiveLabel,
      isNull,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
