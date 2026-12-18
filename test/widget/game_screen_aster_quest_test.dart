import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

class _AsterDialogueRepository implements DialogueRepository {
  final List<String> requestedIds = <String>[];

  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    requestedIds.add(dialogueId);
    return DialogueSequence(
      id: dialogueId,
      speaker: 'Aster',
      lines: <String>['First line', 'Second line', 'Third line'],
      questId: 'pathmere_chapter_1',
      questStepId: 'talk_to_aster',
    );
  }
}

void main() {
  testWidgets('talking to Aster advances the quest to Speak with Nia', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'pathmere_aster_probe',
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      displayName: 'Pathmere',
      objectiveLabel: 'Explore the village',
      npcPlacements: <WorldNpcPlacement>[
        WorldNpcPlacement(
          id: 'aster',
          characterId: 'aster',
          position: const WorldPoint(x: 0, y: -52),
          facing: WorldNpcFacing.down,
          displayHeight: 64,
        ),
      ],
      interactionZones: <WorldInteractionZone>[
        WorldInteractionZone(
          id: 'aster_talk',
          bounds: WorldBounds(left: -60, top: -30, right: 60, bottom: 50),
          dialogueId: 'aster_intro',
          promptLabel: 'Talk',
        ),
      ],
    );
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final asterResources = (await tester.runAsync(loadAsterResources))!;
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    final events = <GameEvent>[];
    final eventSubscription = eventBus.events.listen(events.add);
    final dialogueRepository = _AsterDialogueRepository();
    addTearDown(() async {
      await eventSubscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final container = ProviderContainer(
      overrides: [
        worldDefinitionRepositoryProvider.overrideWithValue(
          _StubWorldDefinitionRepository(definition),
        ),
        characterAnimationResourcesLoaderProvider.overrideWithValue(
          StubCharacterAnimationResourcesLoader([
            resources,
            turinResources,
            asterResources,
          ]),
        ),
        gameEventBusProvider.overrideWithValue(eventBus),
        gameCommandBusProvider.overrideWithValue(commandBus),
        dialogueRepositoryProvider.overrideWithValue(dialogueRepository),
        saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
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
                QuestStep(id: 'talk_to_aster', objective: 'Speak with Aster'),
                QuestStep(id: 'talk_to_nia', objective: 'Speak with Nia'),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    // The welcome sign is already read; Aster's step is the active objective.
    container
        .read(pendingRestoreProvider.notifier)
        .set(
          GameSaveSnapshot(
            schemaVersion: 2,
            slotId: 'primary',
            regionId: 'pathmere_aster_probe',
            playerX: 0,
            playerY: 0,
            inventoryItems: const <SaveItemEntry>[],
            quests: <SaveQuestEntry>[
              SaveQuestEntry(
                questId: 'pathmere_chapter_1',
                status: 'active',
                stepIndex: 1,
              ),
            ],
            updatedAtUtc: DateTime.utc(2026, 12, 6),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: GameScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('Pathmere — Speak with Aster'), findsOneWidget);

    final available = events.whereType<InteractionAvailable>().toList();
    expect(available, isNotEmpty);
    expect(available.last.triggerId, 'aster_talk');
    expect(available.last.dialogueId, 'aster_intro');
    expect(available.last.promptLabel, 'Talk');

    expect(find.byKey(const Key('interact-button')), findsOneWidget);
    expect(find.text('Talk'), findsOneWidget);

    await tester.tap(find.byKey(const Key('interact-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('dialogue-overlay')), findsOneWidget);
    expect(find.text('Aster'), findsOneWidget);
    expect(find.text('First line'), findsOneWidget);
    expect(dialogueRepository.requestedIds, <String>['aster_intro']);

    await tester.tap(find.byKey(const Key('dialogue-action-button')));
    await tester.pump();
    expect(find.text('Second line'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dialogue-action-button')));
    await tester.pump();
    expect(find.text('Third line'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dialogue-action-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
    expect(find.text('Pathmere — Speak with Nia'), findsOneWidget);
    expect(
      container
          .read(questControllerProvider)
          .progressFor('pathmere_chapter_1')
          ?.stepIndex,
      2,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
