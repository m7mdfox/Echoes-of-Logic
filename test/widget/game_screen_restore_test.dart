import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_catalog.dart';
import 'package:echoes_of_logic/features/quests/application/quest_controller.dart';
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

void main() {
  testWidgets('Continue restores position, inventory and puzzles once', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'pathmere_probe',
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      displayName: 'Pathmere',
      objectiveLabel: 'Explore the village',
    );
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final herb = InventoryItem(
      id: 'herb',
      name: 'Healing Herb',
      description: 'A bitter leaf that closes small wounds.',
    );
    final repository = FakeSaveRepository();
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
        saveRepositoryProvider.overrideWithValue(repository),
        itemCatalogProvider.overrideWithValue(ItemCatalog.of([herb])),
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
        questControllerProvider.overrideWith(() => QuestController()),
      ],
    );
    addTearDown(container.dispose);

    await repository.save(
      GameSaveSnapshot(
        schemaVersion: AppConstants.saveSchemaVersion,
        slotId: AppConstants.primarySaveSlot,
        regionId: 'pathmere_probe',
        playerX: 300,
        playerY: -50,
        inventoryItems: <SaveItemEntry>[
          SaveItemEntry(itemId: 'herb', quantity: 2),
          SaveItemEntry(itemId: 'not-authored', quantity: 1),
        ],
        quests: <SaveQuestEntry>[
          SaveQuestEntry(
            questId: 'pathmere_chapter_1',
            status: 'completed',
            stepIndex: 0,
          ),
        ],
        solvedPuzzleIds: ['pathmere_navigation_station', 'routing'],
        updatedAtUtc: DateTime.utc(2026, 12, 5),
      ),
    );
    container.read(puzzleControllerProvider.notifier).replaceSolvedIds({
      'stale',
    });
    expect(
      await container.read(saveControllerProvider.notifier).prepareContinue(),
      isTrue,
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

    final inventory = container.read(inventoryControllerProvider);
    expect(inventory.stacks, hasLength(1));
    expect(inventory.stacks.single.item.id, 'herb');
    expect(inventory.stacks.single.quantity, 2);

    final positions = events.whereType<PlayerPositionChanged>().toList();
    expect(positions, isNotEmpty);
    expect(positions.last.x, closeTo(300, 1e-4));
    expect(positions.last.y, closeTo(-50, 1e-4));
    expect(container.read(pendingRestoreProvider), isNull);
    expect(container.read(puzzleControllerProvider).solvedPuzzleIds, {
      'pathmere_navigation_station',
      'routing',
    });
    expect(
      container
          .read(questControllerProvider)
          .progressFor('pathmere_chapter_1')!
          .status
          .name,
      'completed',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
