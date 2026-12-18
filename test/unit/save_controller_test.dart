import 'dart:convert';

import 'package:drift/native.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_offline_sync_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/quests/application/quest_controller.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_save_repository.dart';

void main() {
  final definition = WorldDefinition(
    id: 'pathmere_village_1',
    bounds: WorldBounds.centered(width: 1200, height: 900),
    spawnPoint: const WorldPoint(x: 0, y: 0),
  );
  final herb = InventoryItem(
    id: 'herb',
    name: 'Healing Herb',
    description: 'A bitter leaf.',
  );

  late FakeSaveRepository repository;
  late SaveDatabase syncDatabase;
  late DriftOfflineSyncRepository syncRepository;
  late ProviderContainer container;

  ProviderContainer createContainer() {
    final created = ProviderContainer(
      overrides: [
        saveRepositoryProvider.overrideWithValue(repository),
        offlineSyncRepositoryProvider.overrideWithValue(syncRepository),
        worldDefinitionProvider.overrideWith(
          (ref, regionId) async => definition,
        ),
      ],
    );
    addTearDown(created.dispose);
    return created;
  }

  setUp(() {
    repository = FakeSaveRepository();
    syncDatabase = SaveDatabase(NativeDatabase.memory());
    syncRepository = DriftOfflineSyncRepository(syncDatabase);
    container = createContainer();
  });

  tearDown(() {
    syncDatabase.close();
  });

  Future<void> loadWorld() =>
      container.read(worldDefinitionProvider('pathmere_village_1').future);

  test('saveNow persists region, position and inventory', () async {
    await loadWorld();
    container.read(playerPositionProvider.notifier).record(120.5, -40);
    container.read(inventoryControllerProvider.notifier).add(herb, quantity: 2);

    await container.read(saveControllerProvider.notifier).saveNow();

    final saved = repository.slots['primary']!;
    expect(saved.schemaVersion, 6);
    expect(saved.regionId, 'pathmere_village_1');
    expect(saved.playerX, 120.5);
    expect(saved.playerY, -40);
    expect(saved.updatedAtUtc.isUtc, isTrue);
    expect(
      saved.inventoryItems.single,
      SaveItemEntry(itemId: 'herb', quantity: 2),
    );
    expect(container.read(saveControllerProvider).phase, SavePhase.saved);
  });

  test('saveNow persists defeated enemies and new game clears them', () async {
    await loadWorld();
    container.read(playerPositionProvider.notifier).record(1, 2);
    container.read(defeatedEnemyPlacementIdsProvider.notifier).replaceAll(
      const <String>['village_2_far_left_boss'],
    );

    await container.read(saveControllerProvider.notifier).saveNow();

    expect(repository.slots['primary']!.defeatedEnemyIds, <String>[
      'village_2_far_left_boss',
    ]);

    await container.read(saveControllerProvider.notifier).startNewGame();
    expect(container.read(defeatedEnemyPlacementIdsProvider), isEmpty);
  });

  test('saveNow records the region the engine reports', () async {
    await loadWorld();
    container
        .read(currentRegionIdProvider.notifier)
        .setRegion('pathmere_village_2');
    container.read(playerPositionProvider.notifier).record(720, 0);

    await container.read(saveControllerProvider.notifier).saveNow();

    expect(repository.slots['primary']!.regionId, 'pathmere_village_2');
    expect(repository.slots['primary']!.playerX, 720);
  });

  test(
    'saveNow stores sorted solved puzzle ids and new game clears them',
    () async {
      container.read(playerPositionProvider.notifier).record(1, 2);
      container.read(puzzleControllerProvider.notifier).replaceSolvedIds({
        'routing',
        'navigation',
      });
      final saveController = container.read(saveControllerProvider.notifier);

      await saveController.saveNow();

      final saved = repository.slots['primary']!;
      expect(saved.solvedPuzzleIds, ['navigation', 'routing']);
      final queued = (await syncRepository.listPending()).single;
      final envelope = SaveEnvelope.fromJson(
        jsonDecode(queued.payloadJson) as Map<String, dynamic>,
      );
      expect(
        SaveEnvelopeCodec.decodeAndVerify(
          envelope,
          key: SaveEnvelopeCodec.defaultEncryptionKey,
        ).solvedPuzzleIds,
        saved.solvedPuzzleIds,
      );

      await saveController.startNewGame();

      expect(container.read(puzzleControllerProvider).solvedPuzzleIds, isEmpty);
      expect(repository.slots, isEmpty);
    },
  );

  test('startNewGame forgets the live region', () async {
    container
        .read(currentRegionIdProvider.notifier)
        .setRegion('pathmere_village_2');

    await container.read(saveControllerProvider.notifier).startNewGame();

    expect(container.read(currentRegionIdProvider), isNull);
  });

  test('saveNow fails cleanly when the world is not ready', () async {
    // Definition not awaited and no position reported: nothing to save.
    await container.read(saveControllerProvider.notifier).saveNow();

    expect(repository.saveCalls, 0);
    expect(container.read(saveControllerProvider).phase, SavePhase.failed);
    expect(
      container.read(saveControllerProvider).feedbackLabel,
      'The world is not ready to save yet.',
    );
  });

  test('saveNow surfaces a storage failure without throwing', () async {
    await loadWorld();
    container.read(playerPositionProvider.notifier).record(1, 2);
    repository.failure = const StorageFailure(
      'disk full',
      code: 'save_write_failed',
    );

    await container.read(saveControllerProvider.notifier).saveNow();

    final status = container.read(saveControllerProvider);
    expect(status.phase, SavePhase.failed);
    expect(status.message, 'disk full');
  });

  test('prepareContinue queues the stored snapshot', () async {
    repository.slots['primary'] = GameSaveSnapshot(
      schemaVersion: 4,
      slotId: 'primary',
      regionId: 'pathmere_village_1',
      playerX: 5,
      playerY: 6,
      updatedAtUtc: DateTime.utc(2026, 12, 5),
    );

    final restored = await container
        .read(saveControllerProvider.notifier)
        .prepareContinue();

    expect(restored, isTrue);
    final pending = container.read(pendingRestoreProvider);
    expect(pending!.playerX, 5);
    expect(container.read(saveControllerProvider).phase, SavePhase.idle);
  });

  test('prepareContinue returns false when nothing is stored', () async {
    final restored = await container
        .read(saveControllerProvider.notifier)
        .prepareContinue();

    expect(restored, isFalse);
    expect(container.read(pendingRestoreProvider), isNull);
  });

  test('prepareContinue reports a read failure', () async {
    repository.failure = const StorageFailure('corrupt', code: 'save_corrupt');

    final restored = await container
        .read(saveControllerProvider.notifier)
        .prepareContinue();

    expect(restored, isFalse);
    expect(container.read(saveControllerProvider).message, 'corrupt');
  });

  test(
    'startNewGame deletes the slot and clears the queued snapshot',
    () async {
      repository.slots['primary'] = GameSaveSnapshot(
        schemaVersion: 4,
        slotId: 'primary',
        regionId: 'pathmere_village_1',
        playerX: 5,
        playerY: 6,
        updatedAtUtc: DateTime.utc(2026, 12, 5),
      );
      await container.read(saveControllerProvider.notifier).prepareContinue();
      expect(container.read(pendingRestoreProvider), isNotNull);

      await container.read(saveControllerProvider.notifier).startNewGame();

      expect(repository.slots, isEmpty);
      expect(repository.deleteCalls, 1);
      expect(container.read(pendingRestoreProvider), isNull);
    },
  );

  test('saveNow persists quest progress and startNewGame resets it', () async {
    QuestController? managedQuestController;
    final questContainer = ProviderContainer(
      overrides: [
        saveRepositoryProvider.overrideWithValue(repository),
        offlineSyncRepositoryProvider.overrideWithValue(syncRepository),
        worldDefinitionProvider.overrideWith(
          (ref, regionId) async => definition,
        ),
        questControllerProvider.overrideWith(() {
          managedQuestController ??= QuestController();
          return managedQuestController!;
        }),
      ],
    );
    addTearDown(questContainer.dispose);
    final questController = questContainer.read(
      questControllerProvider.notifier,
    );
    questController.initialize(<QuestDefinition>[
      QuestDefinition(
        id: 'pathmere_chapter_1',
        displayName: 'Pathmere',
        steps: <QuestStep>[
          QuestStep(id: 'read_welcome_sign', objective: 'Explore the village'),
        ],
      ),
    ]);
    questController.recordObjective('pathmere_chapter_1', 'read_welcome_sign');

    await questContainer.read(
      worldDefinitionProvider('pathmere_village_1').future,
    );
    questContainer.read(playerPositionProvider.notifier).record(1, 2);
    await questContainer.read(saveControllerProvider.notifier).saveNow();

    final saved = repository.slots['primary']!;
    expect(saved.quests, hasLength(1));
    expect(
      saved.quests.single,
      SaveQuestEntry(
        questId: 'pathmere_chapter_1',
        status: 'completed',
        stepIndex: 0,
      ),
    );

    await questContainer.read(saveControllerProvider.notifier).startNewGame();
    expect(
      questController.state.progressFor('pathmere_chapter_1')!.status.name,
      'active',
    );
  });

  test('position tracker records and clears positions', () {
    container.read(playerPositionProvider.notifier).record(3, 4);
    expect(
      container.read(playerPositionProvider),
      const WorldPoint(x: 3, y: 4),
    );

    container.read(playerPositionProvider.notifier).clear();
    expect(container.read(playerPositionProvider), isNull);
  });
}
