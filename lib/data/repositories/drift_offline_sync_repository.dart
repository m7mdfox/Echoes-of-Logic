import 'dart:convert';

import '../../core/crypto/save_envelope.dart';
import '../../features/online/domain/community_post.dart';
import '../database/save_database.dart';

/// A queued offline sync operation.
final class OfflineSyncEntry {
  const OfflineSyncEntry({
    required this.id,
    required this.operationType,
    required this.dedupeKey,
    required this.payloadJson,
    required this.createdAtUtc,
    required this.attemptCount,
  });

  final int id;
  final String operationType;
  final String dedupeKey;
  final String payloadJson;
  final DateTime createdAtUtc;
  final int attemptCount;
}

abstract interface class OfflineSyncRepository {
  Future<void> enqueueSaveSync(SaveEnvelope envelope);
  Future<void> enqueueCommunityPostDraft({
    required String regionId,
    required String title,
    required String body,
    DateTime? createdAtUtc,
  });
  Future<List<OfflineSyncEntry>> listPending();
  Future<void> markCompleted(int id);
  Future<void> recordAttempt(int id);
  Future<int> pendingCount();
}

final class DriftOfflineSyncRepository implements OfflineSyncRepository {
  DriftOfflineSyncRepository(this._database);

  final SaveDatabase _database;

  @override
  Future<void> enqueueSaveSync(SaveEnvelope envelope) async {
    try {
      final payload = jsonEncode(envelope.toJson());
      final dedupeKey = 'save:${envelope.slotId}';
      final now = envelope.updatedAtUtc.millisecondsSinceEpoch;
      await _database.customStatement(
        'INSERT INTO ${SaveDatabase.offlineSyncQueueTable} '
        '(operation_type, dedupe_key, payload_json, created_at_utc, attempt_count) '
        'VALUES (?, ?, ?, ?, 0) '
        'ON CONFLICT(dedupe_key) DO UPDATE SET '
        'payload_json = excluded.payload_json, '
        'created_at_utc = excluded.created_at_utc, '
        'attempt_count = 0',
        <Object?>['cloud_save', dedupeKey, payload, now],
      );
    } on Object catch (_) {
      // Best-effort queueing; never fail the caller.
    }
  }

  @override
  Future<void> enqueueCommunityPostDraft({
    required String regionId,
    required String title,
    required String body,
    DateTime? createdAtUtc,
  }) async {
    final created = (createdAtUtc ?? DateTime.now().toUtc()).toUtc();
    final draft = QueuedCommunityDraft(
      regionId: regionId,
      title: title,
      body: body,
      createdAtUtc: created,
    );
    final dedupeKey = 'community_post:${created.microsecondsSinceEpoch}';
    await _database.customStatement(
      'INSERT INTO ${SaveDatabase.offlineSyncQueueTable} '
      '(operation_type, dedupe_key, payload_json, created_at_utc, attempt_count) '
      'VALUES (?, ?, ?, ?, 0)',
      <Object?>[
        'community_post',
        dedupeKey,
        jsonEncode(draft.toJson()),
        created.millisecondsSinceEpoch,
      ],
    );
  }

  @override
  Future<List<OfflineSyncEntry>> listPending() async {
    final rows = await _database
        .customSelect(
          'SELECT id, operation_type, dedupe_key, payload_json, created_at_utc, '
          'attempt_count FROM ${SaveDatabase.offlineSyncQueueTable} '
          'ORDER BY created_at_utc ASC, id ASC',
        )
        .get();
    return rows
        .map(
          (row) => OfflineSyncEntry(
            id: row.read<int>('id'),
            operationType: row.read<String>('operation_type'),
            dedupeKey: row.read<String>('dedupe_key'),
            payloadJson: row.read<String>('payload_json'),
            createdAtUtc: DateTime.fromMillisecondsSinceEpoch(
              row.read<int>('created_at_utc'),
              isUtc: true,
            ),
            attemptCount: row.read<int>('attempt_count'),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markCompleted(int id) async {
    await _database.customStatement(
      'DELETE FROM ${SaveDatabase.offlineSyncQueueTable} WHERE id = ?',
      <Object?>[id],
    );
  }

  @override
  Future<void> recordAttempt(int id) async {
    await _database.customStatement(
      'UPDATE ${SaveDatabase.offlineSyncQueueTable} '
      'SET attempt_count = attempt_count + 1 WHERE id = ?',
      <Object?>[id],
    );
  }

  @override
  Future<int> pendingCount() async {
    try {
      final rows = await _database
          .customSelect(
            'SELECT COUNT(*) AS c FROM ${SaveDatabase.offlineSyncQueueTable}',
          )
          .get();
      if (rows.isEmpty) return 0;
      return rows.single.read<int>('c');
    } on Object catch (_) {
      return 0;
    }
  }
}
