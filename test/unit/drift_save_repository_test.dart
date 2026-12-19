import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_save_repository.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late SaveDatabase database;
  late DriftSaveRepository repository;

  setUp(() {
    database = SaveDatabase(NativeDatabase.memory());
    repository = DriftSaveRepository(database);
    addTearDown(() => database.close());
  });

  GameSaveSnapshot snapshot({
    String slotId = 'primary',
    String regionId = 'pathmere_village_1',
    double playerX = 120.5,
    double playerY = -40,
    List<SaveItemEntry> items = const <SaveItemEntry>[],
    List<String> defeatedEnemyIds = const <String>[],
    List<String> partyMemberIds = const <String>[],
    List<String> solvedPuzzleIds = const <String>[],
    DateTime? updatedAtUtc,
  }) {
    return GameSaveSnapshot(
      schemaVersion: AppConstants.saveSchemaVersion,
      slotId: slotId,
      regionId: regionId,
      playerX: playerX,
      playerY: playerY,
      inventoryItems: items,
      defeatedEnemyIds: defeatedEnemyIds,
      partyMemberIds: partyMemberIds,
      solvedPuzzleIds: solvedPuzzleIds,
      updatedAtUtc: updatedAtUtc ?? DateTime.utc(2026, 12, 5, 15, 30),
    );
  }

  Matcher storageFailure(String code) =>
      throwsA(isA<StorageFailure>().having((f) => f.code, 'code', code));

  test('round-trips a snapshot including items and solved puzzles', () async {
    final saved = snapshot(
      items: <SaveItemEntry>[
        SaveItemEntry(itemId: 'herb', quantity: 2),
        SaveItemEntry(itemId: 'stone', quantity: 1),
      ],
      solvedPuzzleIds: ['navigation', 'routing'],
    );

    await repository.save(saved);
    final loaded = await repository.load('primary');

    expect(loaded, saved);
    expect(loaded!.playerX, closeTo(120.5, 1e-9));
    expect(loaded.inventoryItems, hasLength(2));
    expect(loaded.updatedAtUtc.isUtc, isTrue);
  });

  test('round-trips defeated enemy placements', () async {
    final saved = snapshot(
      defeatedEnemyIds: const <String>['village_2_far_left_boss'],
    );

    await repository.save(saved);
    final loaded = await repository.load('primary');

    expect(loaded!.defeatedEnemyIds, <String>['village_2_far_left_boss']);
  });

  test('returns null for an unsaved slot', () async {
    expect(await repository.load('primary'), isA<Null>());
    expect(await repository.hasSave('primary'), isFalse);
  });

  test('hasSave reports a written slot', () async {
    await repository.save(snapshot());

    expect(await repository.hasSave('primary'), isTrue);
    expect(await repository.hasSave('primary'), isTrue);
    expect(await repository.hasSave('secondary'), isFalse);
  });

  test('replaces an existing slot', () async {
    await repository.save(snapshot(playerX: 1));
    await repository.save(snapshot(playerX: 900, regionId: 'other'));

    final loaded = await repository.load('primary');
    expect(loaded!.playerX, closeTo(900, 1e-9));
    expect(loaded.regionId, 'other');
  });

  test('deletes a slot and tolerates deleting an absent one', () async {
    await repository.save(snapshot());
    await repository.delete('primary');
    expect(await repository.load('primary'), isA<Null>());

    await repository.delete('primary');
  });

  test('keeps slots independent', () async {
    await repository.save(snapshot(slotId: 'primary', playerX: 1));
    await repository.save(snapshot(slotId: 'secondary', playerX: 2));

    expect((await repository.load('primary'))!.playerX, closeTo(1, 1e-9));
    expect((await repository.load('secondary'))!.playerX, closeTo(2, 1e-9));
  });

  test('round-trips the recruited party', () async {
    final saved = snapshot(
      partyMemberIds: <String>[GameSaveSnapshot.guardianMemberId],
    );

    await repository.save(saved);
    final loaded = await repository.load('primary');

    expect(loaded!.partyMemberIds, <String>['guardian']);
  });

  test('rejects an unsupported stored schema revision', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, quests_json, '
      'schema_version, updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 0, 0, '[]', '[]', 99, 0],
    );

    expect(
      () => repository.load('primary'),
      storageFailure('save_version_mismatch'),
    );
  });

  test('rejects a corrupt inventory payload', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, quests_json, '
      'schema_version, updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 0, 0, 'not json', '[]', 6, 0],
    );

    expect(() => repository.load('primary'), storageFailure('save_corrupt'));
  });

  test('rejects a non-finite stored position', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, quests_json, '
      'schema_version, updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 1e999, 0, '[]', '[]', 6, 0],
    );

    expect(() => repository.load('primary'), storageFailure('save_corrupt'));
  });

  test('rejects corrupt quest progress', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, quests_json, '
      'schema_version, updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 0, 0, '[]', 'not json', 6, 0],
    );

    expect(() => repository.load('primary'), storageFailure('save_corrupt'));
  });

  Future<void> corruptSolvedPuzzles(String slotId, String json) {
    return database.customStatement(
      'UPDATE ${SaveDatabase.saveSlotsTable} SET solved_puzzles_json = ? '
      'WHERE slot_id = ?',
      [json, slotId],
    );
  }

  test(
    'loads solved puzzles from slot_1_previous when slot_1 is corrupt',
    () async {
      final saved = snapshot(slotId: 'slot_1', solvedPuzzleIds: ['navigation']);
      await repository.save(saved);
      await repository.save(
        saved.copyWith(solvedPuzzleIds: ['navigation', 'routing']),
      );
      expect((await repository.load('slot_1'))!.solvedPuzzleIds, [
        'navigation',
        'routing',
      ]);
      await corruptSolvedPuzzles('slot_1', 'not json');

      expect(
        await repository.load('slot_1'),
        saved.copyWith(slotId: 'slot_1_previous'),
      );
    },
  );

  test('reports corrupt solved puzzle JSON when no backup exists', () async {
    await repository.save(snapshot());

    for (final corrupt in ['not json', '', '{}', '[1]', '[" "]', '["a","a"]']) {
      await corruptSolvedPuzzles('primary', corrupt);
      await expectLater(
        repository.load('primary'),
        storageFailure('save_corrupt'),
      );
    }
  });

  for (final version in [5, 6]) {
    test(
      'opens a v$version save created before solved puzzle persistence',
      () async {
        await database.close();
        final hasParty = version == 6;
        database = SaveDatabase(
          NativeDatabase.memory(
            setup: (db) {
              db.execute('''
CREATE TABLE ${SaveDatabase.saveSlotsTable} (
  slot_id TEXT PRIMARY KEY NOT NULL,
  region_id TEXT NOT NULL,
  player_x REAL NOT NULL,
  player_y REAL NOT NULL,
  items_json TEXT NOT NULL,
  quests_json TEXT NOT NULL,
  defeated_enemies_json TEXT NOT NULL DEFAULT '[]',
  coins INTEGER NOT NULL DEFAULT 30,
  collected_pickups_json TEXT NOT NULL DEFAULT '[]',
  ${hasParty ? "party_json TEXT NOT NULL DEFAULT '[\"guardian\"]'," : ''}
  schema_version INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
);
PRAGMA user_version = $version;
INSERT INTO ${SaveDatabase.saveSlotsTable}
  (slot_id, region_id, player_x, player_y, items_json, quests_json,
   coins, collected_pickups_json, schema_version, updated_at_utc)
VALUES ('slot_1', 'pathmere_village_1', 1, 2, '[]', '[]',
        42, '["pickup"]', $version, 0),
       ('slot_1_previous', 'pathmere_village_1', 3, 4, '[]', '[]',
        37, '[]', $version, 0);
''');
            },
          ),
        );
        final migrated = DriftSaveRepository(database);

        final saved = (await migrated.load('slot_1'))!;
        expect(saved.schemaVersion, 6);
        expect(saved.coins, 42);
        expect(saved.collectedPickupIds, ['pickup']);
        expect(saved.partyMemberIds, hasParty ? ['guardian'] : isEmpty);
        expect(saved.solvedPuzzleIds, isEmpty);
        final backup = (await migrated.load('slot_1_previous'))!;
        expect(backup.schemaVersion, 6);
        expect(backup.coins, 37);
        expect(backup.solvedPuzzleIds, isEmpty);
      },
    );
  }

  test('migrates a v1 database to the current revision', () async {
    final tempDir = await Directory.systemTemp.createTemp('eol_save_migration');
    addTearDown(() => tempDir.delete(recursive: true));
    final file = File(p.join(tempDir.path, 'legacy.sqlite'));

    final legacy = _LegacySaveDatabase(NativeDatabase(file));
    await legacy.customSelect('SELECT 1').get();
    await legacy.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, schema_version, '
      'updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 1, 2, '[]', 1, 0],
    );
    await legacy.close();

    final migrated = SaveDatabase(NativeDatabase(file));
    final migratedRepository = DriftSaveRepository(migrated);
    addTearDown(migrated.close);

    final loaded = await migratedRepository.load('primary');
    expect(loaded, isA<GameSaveSnapshot>());
    expect(loaded!.regionId, 'pathmere_village_1');
    expect(loaded.playerX, closeTo(1, 1e-9));
    expect(loaded.quests, isEmpty);

    final rows = await migrated
        .customSelect(
          'SELECT schema_version, quests_json, defeated_enemies_json '
          'FROM ${SaveDatabase.saveSlotsTable} WHERE slot_id = ?',
          variables: <Variable<Object>>[Variable.withString('primary')],
        )
        .get();
    expect(rows.single.read<int>('schema_version'), 6);
    expect(rows.single.read<String>('quests_json'), '[]');
    expect(rows.single.read<String>('defeated_enemies_json'), '[]');
    expect(loaded.partyMemberIds, isEmpty);
  });
}

class _LegacySaveDatabase extends GeneratedDatabase {
  _LegacySaveDatabase(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.database.customStatement('''
CREATE TABLE ${SaveDatabase.saveSlotsTable} (
  slot_id TEXT PRIMARY KEY NOT NULL,
  region_id TEXT NOT NULL,
  player_x REAL NOT NULL,
  player_y REAL NOT NULL,
  items_json TEXT NOT NULL,
  schema_version INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
)
''');
    },
  );
}
