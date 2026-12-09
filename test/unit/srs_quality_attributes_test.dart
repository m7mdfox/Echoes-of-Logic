import 'package:drift/native.dart';
import 'package:echoes_of_logic/app/providers/debug_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_save_repository.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/settings/application/settings_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

GameSaveSnapshot _snapshot({required double x, required int coins}) =>
    GameSaveSnapshot(
      schemaVersion: AppConstants.saveSchemaVersion,
      slotId: 'slot_1',
      regionId: 'pathmere_village_1',
      playerX: x,
      playerY: 0,
      coins: coins,
      updatedAtUtc: DateTime.utc(2026, 12, 9),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('local save backup', () {
    late SaveDatabase database;
    late DriftSaveRepository repository;

    setUp(() {
      database = SaveDatabase(NativeDatabase.memory());
      repository = DriftSaveRepository(database);
      addTearDown(database.close);
    });

    test(
      'falls back to the previous valid snapshot after corruption',
      () async {
        await repository.save(_snapshot(x: 1, coins: 30));
        await repository.save(_snapshot(x: 2, coins: 20));

        await database.customStatement(
          "UPDATE ${SaveDatabase.saveSlotsTable} SET items_json = 'not json' "
          'WHERE slot_id = ?',
          <Object?>['slot_1'],
        );

        final restored = await repository.load('slot_1');
        expect(restored, isNotNull);
        expect(restored!.playerX, 1);
        expect(restored.coins, 30);
      },
    );

    test('delete removes the primary and its backup', () async {
      await repository.save(_snapshot(x: 1, coins: 30));
      await repository.save(_snapshot(x: 2, coins: 20));
      await repository.delete('slot_1');

      expect(await repository.load('slot_1'), isNull);
      final rows = await database
          .customSelect('SELECT slot_id FROM ${SaveDatabase.saveSlotsTable}')
          .get();
      expect(rows, isEmpty);
    });
  });

  group('settings', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('stores supported dialogue scales only', () {
      final controller = container.read(settingsControllerProvider.notifier);
      controller.setDialogueFontScale(1.35);
      expect(
        container.read(settingsControllerProvider).dialogueFontScale,
        1.35,
      );
      expect(() => controller.setDialogueFontScale(1.1), throwsArgumentError);
    });

    test('remaps keys but keeps bindings distinct', () {
      final controller = container.read(settingsControllerProvider.notifier);
      controller.setInteractKey(LogicalKeyboardKey.keyQ);
      expect(
        container.read(settingsControllerProvider).interactKey,
        LogicalKeyboardKey.keyQ,
      );

      controller.setInventoryKey(LogicalKeyboardKey.keyQ);
      expect(
        container.read(settingsControllerProvider).inventoryKey,
        LogicalKeyboardKey.keyI,
      );
    });
  });

  test('first-battle tutorial is remembered for the session', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(firstBattleMercyTutorialSeenProvider), isFalse);
    container.read(firstBattleMercyTutorialSeenProvider.notifier).markSeen();
    expect(container.read(firstBattleMercyTutorialSeenProvider), isTrue);
  });

  test('debug invincibility prevents defeat at zero HP', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final combat = container.read(combatControllerProvider.notifier);
    combat.startDebugEncounter();
    container.read(debugInvincibilityProvider.notifier).setEnabled(true);

    combat.performBasicFight();
    expect(
      container.read(combatControllerProvider)?.phase,
      CombatPhase.enemyDodge,
    );
    combat.completeDodge(hitsTaken: 999);

    final state = container.read(combatControllerProvider)!;
    expect(state.playerStats.hp, greaterThanOrEqualTo(1));
    expect(state.phase, isNot(CombatPhase.defeat));
  });
}
