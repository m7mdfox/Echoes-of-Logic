import 'package:drift/native.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_save_repository.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late SaveDatabase database;
  late DriftSaveRepository repository;

  setUp(() {
    database = SaveDatabase(NativeDatabase.memory());
    repository = DriftSaveRepository(database);
    addTearDown(database.close);
  });

  GameSaveSnapshot snapshot({
    String slotId = 'primary',
    String regionId = 'pathmere_village_1',
    double playerX = 120.5,
    double playerY = -40,
    List<SaveItemEntry> items = const <SaveItemEntry>[],
    DateTime? updatedAtUtc,
  }) {
    return GameSaveSnapshot(
      schemaVersion: 1,
      slotId: slotId,
      regionId: regionId,
      playerX: playerX,
      playerY: playerY,
      inventoryItems: items,
      updatedAtUtc: updatedAtUtc ?? DateTime.utc(2026, 12, 5, 15, 30),
    );
  }

  Matcher storageFailure(String code) =>
      throwsA(isA<StorageFailure>().having((f) => f.code, 'code', code));

  test('round-trips a snapshot including items', () async {
    final saved = snapshot(
      items: <SaveItemEntry>[
        SaveItemEntry(itemId: 'herb', quantity: 2),
        SaveItemEntry(itemId: 'stone', quantity: 1),
      ],
    );

    await repository.save(saved);
    final loaded = await repository.load('primary');

    expect(loaded, saved);
    expect(loaded!.playerX, closeTo(120.5, 1e-9));
    expect(loaded.inventoryItems, hasLength(2));
    expect(loaded.updatedAtUtc.isUtc, isTrue);
  });

  test('returns null for an unsaved slot', () async {
    expect(await repository.load('primary'), isNull);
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
    expect(await repository.load('primary'), isNull);

    await repository.delete('primary');
  });

  test('keeps slots independent', () async {
    await repository.save(snapshot(slotId: 'primary', playerX: 1));
    await repository.save(snapshot(slotId: 'secondary', playerX: 2));

    expect((await repository.load('primary'))!.playerX, closeTo(1, 1e-9));
    expect((await repository.load('secondary'))!.playerX, closeTo(2, 1e-9));
  });

  test('rejects an unsupported stored schema revision', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, schema_version, '
      'updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 0, 0, '[]', 99, 0],
    );

    expect(
      () => repository.load('primary'),
      storageFailure('save_version_mismatch'),
    );
  });

  test('rejects a corrupt inventory payload', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, schema_version, '
      'updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 0, 0, 'not json', 1, 0],
    );

    expect(() => repository.load('primary'), storageFailure('save_corrupt'));
  });

  test('rejects a non-finite stored position', () async {
    await database.customStatement(
      'INSERT INTO ${SaveDatabase.saveSlotsTable} '
      '(slot_id, region_id, player_x, player_y, items_json, schema_version, '
      'updated_at_utc) VALUES (?, ?, ?, ?, ?, ?, ?)',
      <Object?>['primary', 'pathmere_village_1', 1e999, 0, '[]', 1, 0],
    );

    expect(() => repository.load('primary'), storageFailure('save_corrupt'));
  });
}
