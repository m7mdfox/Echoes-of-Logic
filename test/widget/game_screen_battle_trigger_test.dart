import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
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

void main() {
  testWidgets('overworld encounter pauses and resumes movement', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'battle_trigger_probe',
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      displayName: 'Pathmere',
      objectiveLabel: 'Explore the village',
    );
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
          _StubWorldDefinitionRepository(definition),
        ),
        characterAnimationResourcesLoaderProvider.overrideWithValue(
          StubCharacterAnimationResourcesLoader([resources, turinResources]),
        ),
        gameEventBusProvider.overrideWithValue(eventBus),
        gameCommandBusProvider.overrideWithValue(commandBus),
        saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
        battleSoundtrackProvider.overrideWithValue(
          BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
        ),
        battleSequenceLoaderProvider.overrideWithValue(
          PendingBattleSequenceLoader(),
        ),
        questDefinitionsProvider.overrideWith(
          (ref) async => <QuestDefinition>[
            QuestDefinition(
              id: 'pathmere_chapter_1',
              displayName: 'Pathmere',
              steps: <QuestStep>[
                QuestStep(
                  id: 'read_welcome_sign',
                  objective: 'Explore the village',
                ),
              ],
            ),
          ],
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

    expect(find.text('TEST BATTLE'), findsNothing);
    expect(find.text('QA DEBUG'), findsNothing);
    expect(find.byKey(const Key('debug-battle-button')), findsNothing);
    expect(find.byKey(const Key('debug-qa-button')), findsNothing);
    expect(find.text('ENGINE READY'), findsOneWidget);
    expect(find.byKey(const Key('overworld-hud')), findsOneWidget);
    expect(find.byKey(const Key('hud-inventory-button')), findsOneWidget);
    expect(find.byKey(const Key('hud-settings-button')), findsOneWidget);

    eventBus.emit(
      const EnemyEncounterTriggered(
        placementId: 'node',
        enemyId: 'watercooler',
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(BattleScreen), findsOneWidget);
    final pauseCommands = commands
        .whereType<SetPlayerMovementEnabled>()
        .toList();
    expect(pauseCommands, isNotEmpty);
    expect(pauseCommands.last.enabled, isFalse);

    router.pop();
    await tester.pump();
    await tester.pump();

    final resumeCommands = commands
        .whereType<SetPlayerMovementEnabled>()
        .toList();
    expect(resumeCommands.last.enabled, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
