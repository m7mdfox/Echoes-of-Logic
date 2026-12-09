import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_offline_sync_repository.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late SaveDatabase database;
  late DriftOfflineSyncRepository repository;

  setUp(() {
    database = SaveDatabase(NativeDatabase.memory());
    repository = DriftOfflineSyncRepository(database);
    addTearDown(database.close);
  });

  GameSaveSnapshot snapshot({double x = 1}) => GameSaveSnapshot(
    schemaVersion: 4,
    slotId: 'primary',
    regionId: 'pathmere_village_1',
    playerX: x,
    playerY: 2,
    updatedAtUtc: DateTime.utc(2026, 12, 7),
  );

  test('coalesces repeated saves by dedupe key', () async {
    final first = SaveEnvelopeCodec.encode(snapshot(x: 1), key: 'k');
    await repository.enqueueSaveSync(first);
    final second = SaveEnvelopeCodec.encode(snapshot(x: 9), key: 'k');
    await repository.enqueueSaveSync(second);

    final pending = await repository.listPending();
    expect(pending, hasLength(1));
    final json = jsonDecode(pending.single.payloadJson) as Map<String, dynamic>;
    final decoded = SaveEnvelope.fromJson(json);
    expect(decoded.encryptedPayload, second.encryptedPayload);
  });

  test('records attempts and completes', () async {
    final envelope = SaveEnvelopeCodec.encode(snapshot(), key: 'k');
    await repository.enqueueSaveSync(envelope);
    final pending = await repository.listPending();
    expect(pending, hasLength(1));
    await repository.recordAttempt(pending.single.id);
    final afterAttempt = await repository.listPending();
    expect(afterAttempt.single.attemptCount, 1);
    await repository.markCompleted(pending.single.id);
    expect(await repository.pendingCount(), 0);
  });

  test('migrates v2 database to v3 with queue table', () async {
    final tempDir = await Directory.systemTemp.createTemp('eol_sync_migration');
    addTearDown(() => tempDir.delete(recursive: true));
    final file = File(p.join(tempDir.path, 'legacy.sqlite'));

    final legacy = _V2Database(NativeDatabase(file));
    await legacy.customSelect('SELECT 1').get();
    await legacy.close();

    final migrated = SaveDatabase(NativeDatabase(file));
    addTearDown(migrated.close);
    final rows = await migrated
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='${SaveDatabase.offlineSyncQueueTable}'",
        )
        .get();
    expect(rows, isNotEmpty);
  });
}

class _V2Database extends GeneratedDatabase {
  _V2Database(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  int get schemaVersion => 2;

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
  quests_json TEXT NOT NULL,
  schema_version INTEGER NOT NULL,
  updated_at_utc INTEGER NOT NULL
)
''');
    },
  );
}
