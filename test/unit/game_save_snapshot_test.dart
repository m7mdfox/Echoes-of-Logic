import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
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
    List<SaveQuestEntry> quests = const <SaveQuestEntry>[],
    List<String> defeatedEnemyIds = const <String>[],
  }) {
    return GameSaveSnapshot(
      schemaVersion: schemaVersion,
      slotId: slotId,
      regionId: regionId,
      playerX: playerX,
      playerY: playerY,
      inventoryItems: items,
      quests: quests,
      defeatedEnemyIds: defeatedEnemyIds,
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
    test('defaults solved puzzle ids to empty and copies them by value', () {
      final legacy = snapshot();
      expect(legacy.solvedPuzzleIds, isEmpty);

      final ids = <String>[' navigation ', 'routing'];
      final saved = legacy.copyWith(solvedPuzzleIds: ids);
      ids.clear();
      expect(saved.solvedPuzzleIds, ['navigation', 'routing']);
      expect(() => saved.solvedPuzzleIds.clear(), throwsUnsupportedError);
      expect(saved.copyWith(), saved);
      expect(saved.copyWith().hashCode, saved.hashCode);
      expect(saved, isNot(legacy));
      expect(
        saved.copyWith(solvedPuzzleIds: ['navigation', 'other']),
        isNot(saved),
      );
    });

    test('rejects empty and duplicate solved puzzle ids', () {
      expect(
        () => snapshot().copyWith(solvedPuzzleIds: [' ']),
        throwsArgumentError,
      );
      expect(
        () => snapshot().copyWith(solvedPuzzleIds: ['routing', ' routing ']),
        throwsArgumentError,
      );
    });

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

    test('rejects duplicate quest ids', () {
      expect(
        () => snapshot(
          quests: <SaveQuestEntry>[
            SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 0),
            SaveQuestEntry(questId: 'q', status: 'completed', stepIndex: 0),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('exposes an unmodifiable quest list', () {
      final created = snapshot(
        quests: <SaveQuestEntry>[
          SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 0),
        ],
      );

      expect(
        () => created.quests.add(
          SaveQuestEntry(questId: 'q2', status: 'active', stepIndex: 0),
        ),
        throwsUnsupportedError,
      );
    });

    test('holds, copies and compares defeated enemy ids', () {
      final created = snapshot(
        defeatedEnemyIds: const <String>['village_2_far_left_boss'],
      );

      expect(created.defeatedEnemyIds, <String>['village_2_far_left_boss']);
      expect(
        created
            .copyWith(defeatedEnemyIds: const <String>['node_a', 'node_b'])
            .defeatedEnemyIds,
        <String>['node_a', 'node_b'],
      );
      expect(
        created,
        snapshot(defeatedEnemyIds: const <String>['village_2_far_left_boss']),
      );
      expect(
        created,
        isNot(snapshot(defeatedEnemyIds: const <String>['other'])),
      );
    });

    test('defaults defeated enemies to an empty list', () {
      expect(snapshot().defeatedEnemyIds, isEmpty);
    });

    test('rejects duplicate or empty defeated enemy ids', () {
      expect(
        () => snapshot(defeatedEnemyIds: const <String>['a', 'a']),
        throwsArgumentError,
      );
      expect(
        () => snapshot(defeatedEnemyIds: const <String>['  ']),
        throwsArgumentError,
      );
    });

    test('exposes an unmodifiable defeated enemy list', () {
      final created = snapshot(defeatedEnemyIds: const <String>['a']);
      expect(() => created.defeatedEnemyIds.add('b'), throwsUnsupportedError);
    });

    test('compares quests by value', () {
      final created = snapshot(
        quests: <SaveQuestEntry>[
          SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 1),
        ],
      );

      expect(
        created,
        snapshot(
          quests: <SaveQuestEntry>[
            SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 1),
          ],
        ),
      );
      expect(
        created,
        isNot(
          snapshot(
            quests: <SaveQuestEntry>[
              SaveQuestEntry(questId: 'q', status: 'completed', stepIndex: 1),
            ],
          ),
        ),
      );
    });
  });

  group('SaveQuestEntry', () {
    test('validates status and index', () {
      expect(
        () => SaveQuestEntry(questId: '  ', status: 'active', stepIndex: 0),
        throwsArgumentError,
      );
      expect(
        () => SaveQuestEntry(questId: 'q', status: 'bogus', stepIndex: 0),
        throwsArgumentError,
      );
      expect(
        () => SaveQuestEntry(questId: 'q', status: 'active', stepIndex: -1),
        throwsArgumentError,
      );
    });

    test('compares by value', () {
      expect(
        SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 2),
        SaveQuestEntry(questId: 'q', status: 'active', stepIndex: 2),
      );
    });
  });
}
