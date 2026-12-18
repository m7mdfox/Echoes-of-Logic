import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';

/// SQLite database that holds local save data.
///
/// Deliberately codegen-free: the single `save_slots` table is created with
/// [customStatement] and all SQL is issued through `customSelect` /
/// `customStatement`. The [QueryExecutor] is injected, so production opens a
/// file-backed database in the application documents directory while tests open
/// an in-memory one (`NativeDatabase.memory()`).
///
/// Drift tracks its own `user_version` through [schemaVersion] and runs
/// [migration]; the save revision is additionally stored per row so the
/// repository can reject incompatible data with a clear failure.
final class SaveDatabase extends GeneratedDatabase {
  SaveDatabase(super.executor);

  /// Opens the on-device database file.
  ///
  /// Created lazily: nothing touches the file system until the first query, so
  /// screens that never save do not pay for the database.
  factory SaveDatabase.openOnDevice() {
    return SaveDatabase(
      LazyDatabase(() async {
        final directory = await getApplicationDocumentsDirectory();
        final file = File(p.join(directory.path, 'echoes_of_logic.sqlite'));
        return NativeDatabase.createInBackground(file);
      }),
    );
  }

  /// Name of the table holding save slots.
  static const String saveSlotsTable = 'save_slots';

  /// Name of the table holding queued offline sync operations.
  static const String offlineSyncQueueTable = 'offline_sync_queue';

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  int get schemaVersion => AppConstants.saveSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await customStatement('''
CREATE TABLE $saveSlotsTable (
  slot_id TEXT PRIMARY KEY NOT NULL,
  region_id TEXT NOT NULL,
  player_x REAL NOT NULL,
  player_y REAL NOT NULL,
  items_json TEXT NOT NULL,
  quests_json TEXT NOT NULL,
  defeated_enemies_json TEXT NOT NULL DEFAULT '[]',
  coins INTEGER NOT NULL DEFAULT 30,
  collected_pickups_json TEXT NOT NULL DEFAULT '[]',
  party_json TEXT NOT NULL DEFAULT '[]',
  solved_puzzles_json TEXT NOT NULL DEFAULT '[]',
  schema_version INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
)
''');
      await customStatement('''
CREATE TABLE $offlineSyncQueueTable (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  operation_type TEXT NOT NULL,
  dedupe_key TEXT NOT NULL UNIQUE,
  payload_json TEXT NOT NULL,
  created_at_utc INTEGER NOT NULL,
  attempt_count INTEGER NOT NULL DEFAULT 0
)
''');
    },
    onUpgrade: (Migrator migrator, int from, int to) async {
      if (from < 2) {
        // Revision 2 added quest progress. Existing rows keep their region,
        // position and inventory and start with an empty quest list, and are
        // rewritten to the new revision so the row-level check in
        // `DriftSaveRepository` accepts them.
        await migrator.database.customStatement(
          'ALTER TABLE $saveSlotsTable ADD COLUMN quests_json TEXT NOT NULL '
          'DEFAULT \'[]\'',
        );
        await migrator.database.customStatement(
          'UPDATE $saveSlotsTable SET schema_version = 2, quests_json = \'[]\'',
        );
      }
      if (from < 3) {
        // Revision 3 adds the offline sync queue used by the cloud sync
        // controllers. Existing databases gain the table without touching save
        // rows.
        await migrator.database.customStatement('''
CREATE TABLE IF NOT EXISTS $offlineSyncQueueTable (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  operation_type TEXT NOT NULL,
  dedupe_key TEXT NOT NULL UNIQUE,
  payload_json TEXT NOT NULL,
  created_at_utc INTEGER NOT NULL,
  attempt_count INTEGER NOT NULL DEFAULT 0
)
''');
        await migrator.database.customStatement(
          'UPDATE $saveSlotsTable SET schema_version = 3',
        );
      }
      if (from < 4) {
        // Revision 4 adds resolved overworld enemies. Legacy rows start with
        // no defeated enemies and are rewritten to the current revision.
        await migrator.database.customStatement(
          'ALTER TABLE $saveSlotsTable ADD COLUMN defeated_enemies_json TEXT '
          'NOT NULL DEFAULT \'[]\'',
        );
        await migrator.database.customStatement(
          'UPDATE $saveSlotsTable SET schema_version = 4, '
          'defeated_enemies_json = \'[]\'',
        );
      }
      if (from < 5) {
        // Revision 5 adds currency and collected item pickups. Legacy rows
        // start with the new-game coin balance and no collected pickups.
        await migrator.database.customStatement(
          'ALTER TABLE $saveSlotsTable ADD COLUMN coins INTEGER '
          'NOT NULL DEFAULT 30',
        );
        await migrator.database.customStatement(
          'ALTER TABLE $saveSlotsTable ADD COLUMN collected_pickups_json '
          'TEXT NOT NULL DEFAULT \'[]\'',
        );
        await migrator.database.customStatement(
          'UPDATE $saveSlotsTable SET schema_version = 5, coins = 30, '
          'collected_pickups_json = \'[]\'',
        );
      }
      if (from < 6) {
        // Revision 6 adds the recruited party and solved puzzles.
        await transaction(() async {
          await customStatement(
            'ALTER TABLE $saveSlotsTable ADD COLUMN party_json TEXT '
            'NOT NULL DEFAULT \'[]\'',
          );
          await _addSolvedPuzzlesColumn();
          await customStatement(
            'UPDATE $saveSlotsTable SET schema_version = 6',
          );
        });
      }
    },
    beforeOpen: (details) async {
      if (details.versionBefore == 6) {
        // Earlier v6 databases already have party_json. Add the new column
        // without resetting any existing progress.
        await transaction(() async {
          final columns = await customSelect(
            'PRAGMA table_info($saveSlotsTable)',
          ).get();
          if (!columns.any(
            (column) => column.read<String>('name') == 'solved_puzzles_json',
          )) {
            await _addSolvedPuzzlesColumn();
          }
        });
      }
    },
  );

  Future<void> _addSolvedPuzzlesColumn() => customStatement(
    'ALTER TABLE $saveSlotsTable ADD COLUMN solved_puzzles_json TEXT '
    'NOT NULL DEFAULT \'[]\'',
  );
}
