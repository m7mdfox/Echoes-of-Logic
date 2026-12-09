import 'dart:io';

import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/data/serialization/item_json_codec.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_action.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_engine.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/combatant_stats.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_fixtures.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ItemJsonCodec', () {
    const codec = ItemJsonCodec();

    test('parses all four authored item files', () {
      final ids = <String>[];
      for (final name in <String>[
        'logic_tonic',
        'stamina_cell',
        'health_potion',
        'energy_potion',
        'holographic_map_device',
        'nias_handmade_map',
      ]) {
        final definition = codec.decode(
          File('assets/game_data/items/$name.json').readAsStringSync(),
        );
        expect(definition.id, name);
        ids.add(definition.id);
      }
      expect(ids, <String>[
        'logic_tonic',
        'stamina_cell',
        'health_potion',
        'energy_potion',
        'holographic_map_device',
        'nias_handmade_map',
      ]);
    });

    test('authored values match the synchronous fallback', () {
      for (final path in <String>[
        'logic_tonic',
        'stamina_cell',
        'health_potion',
        'energy_potion',
        'holographic_map_device',
        'nias_handmade_map',
      ]) {
        final decoded = codec.decode(
          File('assets/game_data/items/$path.json').readAsStringSync(),
        );
        expect(decoded, fallbackItemById(path));
      }
    });

    test('parses consumable effects and key-item categories', () {
      final tonic = codec.decode(
        File('assets/game_data/items/logic_tonic.json').readAsStringSync(),
      );
      expect(tonic.category, ItemCategory.consumable);
      expect(tonic.price, 15);
      expect(tonic.healHp, 10);

      final map = codec.decode(
        File(
          'assets/game_data/items/nias_handmade_map.json',
        ).readAsStringSync(),
      );
      expect(map.category, ItemCategory.keyItem);
      expect(map.price, 0);
      expect(map.effect, isNull);
    });
  });

  group('InventoryController currency', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('starts with 30 coins and never goes negative', () {
      final controller = container.read(inventoryControllerProvider.notifier);
      expect(container.read(inventoryControllerProvider).coins, 30);

      expect(controller.spendCoins(31), isFalse);
      expect(container.read(inventoryControllerProvider).coins, 30);
      expect(controller.spendCoins(30), isTrue);
      expect(container.read(inventoryControllerProvider).coins, 0);
      expect(controller.spendCoins(1), isFalse);
      expect(container.read(inventoryControllerProvider).coins, 0);
    });

    test('purchase deducts the exact price and adds one item', () {
      final controller = container.read(inventoryControllerProvider.notifier);
      final tonic = fallbackItemById('logic_tonic')!;

      expect(controller.purchase(tonic), isTrue);
      var state = container.read(inventoryControllerProvider);
      expect(state.coins, 15);
      expect(state.stacks.single.item.id, 'logic_tonic');
      expect(state.stacks.single.quantity, 1);

      expect(controller.purchase(tonic), isTrue);
      state = container.read(inventoryControllerProvider);
      expect(state.coins, 0);
      expect(state.stacks.single.quantity, 2);

      expect(controller.purchase(tonic), isFalse);
      expect(container.read(inventoryControllerProvider).coins, 0);
    });
  });

  test('GameSaveSnapshot round-trips coins and collected pickup ids', () {
    final snapshot = GameSaveSnapshot(
      schemaVersion: 5,
      slotId: 'primary',
      regionId: 'pathmere_village_1',
      playerX: 1,
      playerY: 2,
      coins: 27,
      collectedPickupIds: const <String>['village_1_logic_tonic'],
      updatedAtUtc: DateTime.utc(2026, 12, 9),
    );

    final envelope = SaveEnvelopeCodec.encode(snapshot, key: 'secret');
    final decoded = SaveEnvelopeCodec.decodeAndVerify(envelope, key: 'secret');
    expect(decoded.coins, 27);
    expect(decoded.collectedPickupIds, <String>['village_1_logic_tonic']);

    final copy = snapshot.copyWith(coins: 9);
    expect(copy.coins, 9);
    expect(copy.collectedPickupIds, <String>['village_1_logic_tonic']);
  });

  group('combat consumables', () {
    const engine = CombatEngine();

    test('Logic Tonic restores HP and consumes one inventory unit', () {
      final state = engine.startEncounter(
        encounterId: 'test',
        enemy: watercooler,
        playerStats: PlayerCombatStats(
          hp: 5,
          maxHp: 20,
          stamina: 5,
          maxStamina: 20,
        ),
        skills: const <CombatSkillDefinition>[],
      );
      final definition = fallbackItemById('logic_tonic')!;
      final result = engine.applyPlayerAction(
        state,
        UseItemAction(definition.id, healAmount: definition.healHp),
      );

      expect(result.playerStats.hp, 15);
      expect(result.phase, isNot(CombatPhase.playerTurn));

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final inventory = container.read(inventoryControllerProvider.notifier);
      inventory.add(definition.toInventoryItem());
      final effect = container
          .read(inventoryControllerProvider.notifier)
          .consumeSelected();
      expect((effect as dynamic).amount, 10);
      expect(container.read(inventoryControllerProvider).stacks, isEmpty);
    });

    test('Stamina Cell restores Stamina', () {
      final state = engine.startEncounter(
        encounterId: 'test',
        enemy: watercooler,
        playerStats: PlayerCombatStats(
          hp: 20,
          maxHp: 20,
          stamina: 5,
          maxStamina: 20,
        ),
        skills: const <CombatSkillDefinition>[],
      );
      final definition = fallbackItemById('stamina_cell')!;
      final result = engine.applyPlayerAction(
        state,
        UseItemAction(definition.id, restoreStamina: definition.restoreStamina),
      );

      expect(result.playerStats.stamina, 15);
      expect(result.phase, isNot(CombatPhase.playerTurn));
    });
  });
}
