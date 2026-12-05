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
  schema_version INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
)
''');
    },
  );
}
