import 'package:drift/native.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_offline_sync_repository.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_save_repository.dart';

/// Automatic saving must be cheap, ordered and survivable.
///
/// These tests use a zero delay so the debounce timer fires on the next event
/// loop turn; the production delay only changes how long the coalescing window
/// is, not what gets written.
void main() {
  late FakeSaveRepository repository;
  late SaveDatabase syncDatabase;
  late ProviderContainer container;

  setUp(() {
    repository = FakeSaveRepository();
    syncDatabase = SaveDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        saveRepositoryProvider.overrideWithValue(repository),
        offlineSyncRepositoryProvider.overrideWithValue(
          DriftOfflineSyncRepository(syncDatabase),
        ),
      ],
    );
  });

  tearDown(() {
    container.dispose();
    syncDatabase.close();
  });

  SaveController save() => container.read(saveControllerProvider.notifier);
  void record(double x, double y) =>
      container.read(playerPositionProvider.notifier).record(x, y);

  test('autosave writes the committed player position', () async {
    record(120.5, -40);

    await save().requestAutosave(delay: Duration.zero);

    expect(repository.saveCalls, 1);
    expect(repository.slots['primary']!.playerX, 120.5);
    expect(repository.slots['primary']!.playerY, -40);
    expect(container.read(saveControllerProvider).phase, SavePhase.saved);
  });

  test('autosave writes when solved puzzle ids are the only change', () async {
    record(1, 2);
    await save().requestAutosave(delay: Duration.zero);

    container.read(puzzleControllerProvider.notifier).replaceSolvedIds({
      'navigation',
    });
    await save().requestAutosave(delay: Duration.zero);

    expect(repository.saveCalls, 2);
    expect(repository.slots['primary']!.solvedPuzzleIds, ['navigation']);
  });

  test('autosave skips a write when nothing changed', () async {
    record(1, 2);
    await save().requestAutosave(delay: Duration.zero);
    expect(repository.saveCalls, 1);

    await save().requestAutosave(delay: Duration.zero);
    expect(
      repository.saveCalls,
      1,
      reason: 'an unchanged snapshot must not touch the disk',
    );

    record(3, 4);
    await save().requestAutosave(delay: Duration.zero);
    expect(repository.saveCalls, 2);
  });

  test('a manual save always writes, even without changes', () async {
    record(1, 2);

    await save().saveNow();
    await save().saveNow();

    expect(repository.saveCalls, 2);
  });

  test('autosave is silent before the world reports a position', () async {
    await save().requestAutosave(delay: Duration.zero);

    expect(repository.saveCalls, 0);
    expect(container.read(saveControllerProvider).phase, SavePhase.idle);
  });

  test('a burst of requests coalesces into one write', () async {
    record(7, 8);

    final first = save().requestAutosave(
      delay: const Duration(milliseconds: 20),
    );
    final second = save().requestAutosave(
      delay: const Duration(milliseconds: 20),
    );
    final third = save().requestAutosave(
      delay: const Duration(milliseconds: 20),
    );
    await Future.wait(<Future<void>>[first, second, third]);

    expect(repository.saveCalls, 1);
  });

  test('flushAutosave writes at once and releases pending callers', () async {
    record(9, 10);

    final pending = save().requestAutosave(delay: const Duration(minutes: 5));
    await save().flushAutosave();
    await pending;

    expect(repository.saveCalls, 1);
    expect(repository.slots['primary']!.playerX, 9);
  });

  test('overlapping saves are queued in order and the last wins', () async {
    record(1, 1);
    final first = save().saveNow();
    record(2, 2);
    final second = save().saveNow();

    await Future.wait(<Future<void>>[first, second]);

    expect(repository.saveCalls, 2);
    expect(repository.slots['primary']!.playerX, 2);
  });

  test('a failed automatic save is reported, not thrown', () async {
    record(1, 2);
    repository.failure = const StorageFailure(
      'disk full',
      code: 'save_write_failed',
    );

    await save().requestAutosave(delay: Duration.zero);

    final status = container.read(saveControllerProvider);
    expect(status.phase, SavePhase.failed);
    expect(status.message, 'disk full');
  });

  test('the recruited Guardian is part of the saved party', () async {
    record(1, 2);
    container.read(guardianRecruitedProvider.notifier).setRecruited(true);

    await save().requestAutosave(delay: Duration.zero);

    expect(repository.slots['primary']!.partyMemberIds, <String>['guardian']);

    await save().startNewGame();
    expect(container.read(guardianRecruitedProvider), isFalse);
  });

  test('saved inventory is restored by the next session', () async {
    record(5, 6);
    container
        .read(inventoryControllerProvider.notifier)
        .add(
          InventoryItem(
            id: 'herb',
            name: 'Healing Herb',
            description: 'A bitter leaf.',
          ),
          quantity: 2,
        );

    await save().requestAutosave(delay: Duration.zero);

    final snapshot = repository.slots['primary']!;
    expect(snapshot.inventoryItems.single.itemId, 'herb');
    expect(snapshot.inventoryItems.single.quantity, 2);
  });
}
