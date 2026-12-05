import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GameSaveSnapshot snapshot({
    int schemaVersion = 1,
    String slotId = 'primary',
    String regionId = 'pathmere_village_1',
    double playerX = 12.5,
    double playerY = -8,
    DateTime? updatedAtUtc,
    List<SaveItemEntry> items = const <SaveItemEntry>[],
  }) {
    return GameSaveSnapshot(
      schemaVersion: schemaVersion,
      slotId: slotId,
      regionId: regionId,
      playerX: playerX,
      playerY: playerY,
      inventoryItems: items,
      updatedAtUtc: updatedAtUtc ?? DateTime.utc(2026, 12, 5, 12),
    );
  }

  group('SaveItemEntry', () {
    test('validates identity and quantity', () {
      expect(
        () => SaveItemEntry(itemId: '  ', quantity: 1),
        throwsArgumentError,
      );
      expect(
        () => SaveItemEntry(itemId: 'herb', quantity: 0),
        throwsArgumentError,
      );
    });

    test('compares by value', () {
      expect(
        SaveItemEntry(itemId: 'herb', quantity: 2),
        SaveItemEntry(itemId: 'herb', quantity: 2),
      );
      expect(
        SaveItemEntry(itemId: 'herb', quantity: 2),
        isNot(SaveItemEntry(itemId: 'herb', quantity: 3)),
      );
    });
  });

  group('GameSaveSnapshot', () {
    test('holds its fields and compares by value', () {
      final created = snapshot(
        items: <SaveItemEntry>[SaveItemEntry(itemId: 'herb', quantity: 2)],
      );

      expect(created.slotId, 'primary');
      expect(created.regionId, 'pathmere_village_1');
      expect(created.playerX, 12.5);
      expect(created.playerY, -8);
      expect(created.inventoryItems, hasLength(1));
      expect(
        created,
        snapshot(
          items: <SaveItemEntry>[SaveItemEntry(itemId: 'herb', quantity: 2)],
        ),
      );
      expect(
        created,
        isNot(
          snapshot(
            items: <SaveItemEntry>[SaveItemEntry(itemId: 'herb', quantity: 3)],
          ),
        ),
      );
    });

    test('exposes an unmodifiable item list', () {
      final created = snapshot(
        items: <SaveItemEntry>[SaveItemEntry(itemId: 'herb', quantity: 1)],
      );

      expect(
        () => created.inventoryItems.add(
          SaveItemEntry(itemId: 'stone', quantity: 1),
        ),
        throwsUnsupportedError,
      );
    });

    test('rejects invalid revisions and identities', () {
      expect(() => snapshot(schemaVersion: 0), throwsArgumentError);
      expect(() => snapshot(slotId: '   '), throwsArgumentError);
      expect(() => snapshot(regionId: ''), throwsArgumentError);
    });

    test('rejects non-finite coordinates', () {
      expect(() => snapshot(playerX: double.nan), throwsArgumentError);
      expect(() => snapshot(playerY: double.infinity), throwsArgumentError);
    });

    test('rejects a non-UTC timestamp', () {
      expect(
        () => snapshot(updatedAtUtc: DateTime(2026, 12, 5, 12)),
        throwsArgumentError,
      );
    });

    test('rejects duplicate item ids', () {
      expect(
        () => snapshot(
          items: <SaveItemEntry>[
            SaveItemEntry(itemId: 'herb', quantity: 1),
            SaveItemEntry(itemId: 'herb', quantity: 2),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
