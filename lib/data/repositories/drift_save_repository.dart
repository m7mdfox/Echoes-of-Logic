import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_failure.dart';
import '../../features/save/domain/game_save_snapshot.dart';
import '../../features/save/domain/save_item_entry.dart';
import '../../features/save/domain/save_quest_entry.dart';
import '../../features/save/domain/save_repository.dart';
import '../database/save_database.dart';

/// [SaveRepository] backed by the local SQLite database.
///
/// Every statement is parameterised, and every infrastructure error, corrupt
/// payload or schema mismatch leaves this class as a [StorageFailure] so the
/// application layer never sees a SQLite or JSON exception.
final class DriftSaveRepository implements SaveRepository {
  DriftSaveRepository(this._database);

  final SaveDatabase _database;

  static String previousSlotId(String slotId) => '${slotId}_previous';

  @override
  Future<GameSaveSnapshot?> load(String slotId) async {
    final row = await _select(slotId);
    if (row == null) {
      return null;
    }
    try {
      return _decode(slotId, row);
    } on StorageFailure catch (failure) {
      if (failure.code != 'save_corrupt') {
        rethrow;
      }
      final backup = await _select(previousSlotId(slotId));
      if (backup == null) {
        rethrow;
      }
      return _decode(previousSlotId(slotId), backup);
    }
  }

  Future<QueryRow?> _select(String slotId) async {
    final rows = await _read(
      () => _database
          .customSelect(
            'SELECT region_id, player_x, player_y, items_json, quests_json, '
            'defeated_enemies_json, coins, collected_pickups_json, '
            'party_json, solved_puzzles_json, schema_version, updated_at_utc FROM '
            '${SaveDatabase.saveSlotsTable} WHERE slot_id = ? LIMIT 1',
            variables: <Variable<Object>>[Variable.withString(slotId)],
          )
          .get(),
    );
    return rows.isEmpty ? null : rows.single;
  }

  @override
  Future<void> save(GameSaveSnapshot snapshot) async {
    GameSaveSnapshot? previous;
    try {
      previous = await load(snapshot.slotId);
    } on AppFailure catch (_) {
      // A corrupt primary has no valid snapshot to preserve.
    }
    if (previous != null) {
      await _writeSnapshot(previousSlotId(snapshot.slotId), previous);
    }
    await _writeSnapshot(snapshot.slotId, snapshot);
  }

  Future<void> _writeSnapshot(String slotId, GameSaveSnapshot snapshot) async {
    await _write(
      () => _database.customStatement(
        'INSERT OR REPLACE INTO ${SaveDatabase.saveSlotsTable} '
        '(slot_id, region_id, player_x, player_y, items_json, quests_json, '
        'defeated_enemies_json, coins, collected_pickups_json, party_json, '
        'solved_puzzles_json, schema_version, updated_at_utc) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          slotId,
          snapshot.regionId,
          snapshot.playerX,
          snapshot.playerY,
          _encodeItems(snapshot.inventoryItems),
          _encodeQuests(snapshot.quests),
          _encodeDefeatedEnemies(snapshot.defeatedEnemyIds),
          snapshot.coins,
          jsonEncode(snapshot.collectedPickupIds),
          jsonEncode(snapshot.partyMemberIds),
          jsonEncode(snapshot.solvedPuzzleIds),
          snapshot.schemaVersion,
          snapshot.updatedAtUtc.millisecondsSinceEpoch,
        ],
      ),
    );
  }

  @override
  Future<void> delete(String slotId) async {
    await _write(
      () => _database.customStatement(
        'DELETE FROM ${SaveDatabase.saveSlotsTable} WHERE slot_id IN (?, ?)',
        <Object?>[slotId, previousSlotId(slotId)],
      ),
    );
  }

  @override
  Future<bool> hasSave(String slotId) async {
    final rows = await _read(
      () => _database
          .customSelect(
            'SELECT 1 AS present FROM ${SaveDatabase.saveSlotsTable} '
            'WHERE slot_id = ? LIMIT 1',
            variables: <Variable<Object>>[Variable.withString(slotId)],
          )
          .get(),
    );
    return rows.isNotEmpty;
  }

  GameSaveSnapshot _decode(String slotId, QueryRow row) {
    final version = row.read<int>('schema_version');
    if (version != AppConstants.saveSchemaVersion) {
      throw StorageFailure(
        'Save revision $version is not supported by schema revision '
        '${AppConstants.saveSchemaVersion}.',
        code: 'save_version_mismatch',
      );
    }
    final items = _decodeItems(row.read<String>('items_json'));
    final quests = _decodeQuests(row.read<String>('quests_json'));
    final defeatedEnemies = _decodeDefeatedEnemies(
      row.data['defeated_enemies_json'],
    );
    final collectedPickups = _decodeStringList(
      row.data['collected_pickups_json'],
      'collected pickups',
    );
    final partyMembers = _decodeStringList(
      row.data['party_json'],
      'party members',
    );
    final solvedPuzzles = _decodeStringList(
      row.data['solved_puzzles_json'],
      'solved puzzles',
      allowBlank: false,
    );
    try {
      return GameSaveSnapshot(
        schemaVersion: version,
        slotId: slotId,
        regionId: row.read<String>('region_id'),
        playerX: row.read<double>('player_x'),
        playerY: row.read<double>('player_y'),
        inventoryItems: items,
        quests: quests,
        defeatedEnemyIds: defeatedEnemies,
        coins: row.read<int>('coins'),
        collectedPickupIds: collectedPickups,
        partyMemberIds: partyMembers,
        solvedPuzzleIds: solvedPuzzles,
        updatedAtUtc: DateTime.fromMillisecondsSinceEpoch(
          row.read<int>('updated_at_utc'),
          isUtc: true,
        ),
      );
    } on ArgumentError catch (error, stackTrace) {
      throw StorageFailure(
        'The stored save is not valid: ${error.message}',
        code: 'save_corrupt',
        stackTrace: stackTrace,
      );
    }
  }

  String _encodeItems(List<SaveItemEntry> items) {
    return jsonEncode(<Map<String, Object>>[
      for (final item in items)
        <String, Object>{'id': item.itemId, 'quantity': item.quantity},
    ]);
  }

  List<SaveItemEntry> _decodeItems(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! List<Object?>) {
        throw const FormatException('inventory is not a JSON array');
      }
      return <SaveItemEntry>[
        for (final entry in decoded)
          SaveItemEntry(
            itemId: (entry as Map<String, Object?>)['id']! as String,
            quantity: (entry['quantity']! as num).toInt(),
          ),
      ];
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The saved inventory could not be decoded: $error',
        code: 'save_corrupt',
        stackTrace: stackTrace,
      );
    }
  }

  String _encodeQuests(List<SaveQuestEntry> quests) {
    return jsonEncode(<Map<String, Object>>[
      for (final quest in quests)
        <String, Object>{
          'id': quest.questId,
          'status': quest.status,
          'stepIndex': quest.stepIndex,
        },
    ]);
  }

  String _encodeDefeatedEnemies(List<String> enemyIds) => jsonEncode(enemyIds);

  List<String> _decodeStringList(
    Object? raw,
    String label, {
    bool allowBlank = true,
  }) {
    if (allowBlank && (raw is! String || raw.trim().isEmpty)) {
      return const <String>[];
    }
    try {
      final decoded = jsonDecode(raw as String);
      if (decoded is! List<Object?>) {
        throw FormatException('$label is not a JSON array');
      }
      return <String>[
        for (final entry in decoded)
          if (entry is String)
            entry
          else
            throw FormatException('$label entries must be strings'),
      ];
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The saved $label could not be decoded: $error',
        code: 'save_corrupt',
        stackTrace: stackTrace,
      );
    }
  }

  List<String> _decodeDefeatedEnemies(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) {
      return const <String>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        throw const FormatException('defeated enemies is not a JSON array');
      }
      return <String>[
        for (final entry in decoded)
          if (entry is String)
            entry
          else
            throw const FormatException('defeated enemy ids must be strings'),
      ];
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The saved defeated enemies could not be decoded: $error',
        code: 'save_corrupt',
        stackTrace: stackTrace,
      );
    }
  }

  List<SaveQuestEntry> _decodeQuests(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! List<Object?>) {
        throw const FormatException('quest progress is not a JSON array');
      }
      return <SaveQuestEntry>[
        for (final entry in decoded)
          SaveQuestEntry(
            questId: (entry as Map<String, Object?>)['id']! as String,
            status: entry['status']! as String,
            stepIndex: (entry['stepIndex']! as num).toInt(),
          ),
      ];
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The saved quest progress could not be decoded: $error',
        code: 'save_corrupt',
        stackTrace: stackTrace,
      );
    }
  }

  Future<T> _read<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on AppFailure {
      rethrow;
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The local save could not be read: $error',
        code: 'save_read_failed',
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _write(Future<void> Function() operation) async {
    try {
      await operation();
    } on AppFailure {
      rethrow;
    } catch (error, stackTrace) {
      throw StorageFailure(
        'The local save could not be written: $error',
        code: 'save_write_failed',
        stackTrace: stackTrace,
      );
    }
  }
}
