import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/crypto/save_envelope.dart';
import '../../../core/errors/app_failure.dart';
import '../../../data/repositories/drift_offline_sync_repository.dart';
import '../../../features/save/application/save_controller.dart';
import '../../../features/save/domain/game_save_snapshot.dart';
import '../domain/auth_session.dart';
import '../domain/cloud_save_record.dart';
import '../domain/community_post.dart';
import '../domain/online_repository.dart';

final class CloudSyncState {
  const CloudSyncState({
    this.isSyncing = false,
    this.pendingCount = 0,
    this.lastSyncedAtUtc,
    this.lastError,
  });

  final bool isSyncing;
  final int pendingCount;
  final DateTime? lastSyncedAtUtc;
  final String? lastError;

  CloudSyncState copyWith({
    bool? isSyncing,
    int? pendingCount,
    DateTime? lastSyncedAtUtc,
    String? lastError,
    bool clearError = false,
  }) {
    return CloudSyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAtUtc: lastSyncedAtUtc ?? this.lastSyncedAtUtc,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

final class CloudSyncController extends Notifier<CloudSyncState> {
  @override
  CloudSyncState build() {
    _refreshPendingCount();
    return const CloudSyncState();
  }

  OfflineSyncRepository get _sync => ref.read(offlineSyncRepositoryProvider);
  OnlineRepository get _online => ref.read(onlineRepositoryProvider);

  AuthSession? get _session => ref.read(authControllerProvider);

  bool get _canSync {
    final session = _session;
    if (session == null) return false;
    if (session.isChildAccount && !session.parentalConsentGranted) return false;
    return true;
  }

  Future<void> _refreshPendingCount() async {
    try {
      final count = await _sync.pendingCount();
      state = state.copyWith(pendingCount: count);
    } on Object catch (_) {
      // Keep the last known count.
    }
  }

  Future<void> refreshPendingCount() => _refreshPendingCount();

  Future<void> flushQueue() async {
    if (state.isSyncing || !_canSync) return;
    state = state.copyWith(isSyncing: true, clearError: true);
    final session = _session!;
    int? currentId;
    try {
      final pending = await _sync.listPending();
      for (final item in pending) {
        currentId = item.id;
        if (item.operationType == 'cloud_save') {
          final envelope = SaveEnvelope.fromJson(
            jsonDecode(item.payloadJson) as Map<String, dynamic>,
          );
          await _online.uploadCloudSave(
            token: session.token,
            envelope: envelope,
          );
        } else if (item.operationType == 'community_post') {
          final draft = QueuedCommunityDraft.fromJson(
            jsonDecode(item.payloadJson) as Map<String, dynamic>,
          );
          await _online.submitCommunityPost(
            token: session.token,
            regionId: draft.regionId,
            title: draft.title,
            body: draft.body,
          );
        }
        await _sync.markCompleted(item.id);
        currentId = null;
      }
      state = state.copyWith(
        isSyncing: false,
        pendingCount: await _sync.pendingCount(),
        lastSyncedAtUtc: DateTime.now().toUtc(),
        clearError: true,
      );
    } on Object catch (error) {
      if (currentId != null) {
        try {
          await _sync.recordAttempt(currentId);
        } catch (_) {
          // Best effort.
        }
      }
      state = state.copyWith(
        isSyncing: false,
        pendingCount: await _safePendingCount(),
        lastError: error.toString(),
      );
    }
  }

  Future<int> _safePendingCount() async {
    try {
      return await _sync.pendingCount();
    } on Object catch (_) {
      return state.pendingCount;
    }
  }

  Future<bool> restoreFromCloud({String slotId = 'slot_1'}) async {
    final session = _session;
    if (session == null ||
        (session.isChildAccount && !session.parentalConsentGranted)) {
      throw StateError('Authentication required.');
    }
    final key = SaveEnvelopeCodec.defaultEncryptionKey;
    var usedFallback = false;
    CloudSaveRecord record = await _online.fetchCloudSave(
      token: session.token,
      slotId: slotId,
    );
    SaveEnvelope envelope = SaveEnvelope(
      slotId: slotId,
      regionId: record.regionId,
      schemaVersion: record.schemaVersion,
      updatedAtUtc: DateTime.parse(record.updatedAtUtc).toUtc(),
      encryptedPayload: record.encryptedPayload,
      checksumSha256: record.checksumSha256,
    );
    GameSaveSnapshot snapshot;
    try {
      snapshot = SaveEnvelopeCodec.decodeAndVerify(envelope, key: key);
    } on ValidationFailure {
      usedFallback = true;
      record = await _online.fetchCloudSave(
        token: session.token,
        slotId: slotId,
        fallbackPrevious: true,
      );
      envelope = SaveEnvelope(
        slotId: slotId,
        regionId: record.regionId,
        schemaVersion: record.schemaVersion,
        updatedAtUtc: DateTime.parse(record.updatedAtUtc).toUtc(),
        encryptedPayload: record.encryptedPayload,
        checksumSha256: record.checksumSha256,
      );
      snapshot = SaveEnvelopeCodec.decodeAndVerify(envelope, key: key);
    }
    final saveRepository = ref.read(saveRepositoryProvider);
    await saveRepository.save(snapshot);
    ref.invalidate(hasSaveProvider);
    return usedFallback;
  }
}
