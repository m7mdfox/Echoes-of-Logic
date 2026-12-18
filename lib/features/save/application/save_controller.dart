import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/crypto/save_envelope.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/events/game_event.dart';
import '../../exploration/domain/world_point.dart';
import '../../inventory/application/inventory_controller.dart';
import '../../quests/domain/quest_progress.dart';
import '../domain/game_save_snapshot.dart';
import '../domain/save_item_entry.dart';
import '../domain/save_quest_entry.dart';

/// Stage of the most recent save attempt.
enum SavePhase { idle, saving, saved, failed }

/// Player-facing state of the save action.
final class SaveStatus {
  const SaveStatus({
    this.phase = SavePhase.idle,
    this.message,
    this.savedAtUtc,
  });

  final SavePhase phase;

  /// Failure text when [phase] is [SavePhase.failed].
  final String? message;

  /// When the last successful save was written.
  final DateTime? savedAtUtc;

  bool get isSaving => phase == SavePhase.saving;

  /// Short line rendered next to the save action, or `null` when idle.
  String? get feedbackLabel => switch (phase) {
    SavePhase.idle => null,
    SavePhase.saving => 'SAVING…',
    SavePhase.saved => 'SAVED',
    SavePhase.failed => message ?? 'SAVE FAILED',
  };
}

/// Latest player position reported by the engine.
///
/// The engine emits [PlayerPositionChanged] instead of exposing the player
/// component, and `GameScreen` forwards each event here. A save reads this
/// value; movement is paused when saving, and the engine emits on pause, so the
/// snapshot holds the resting position.
final class PlayerPositionTracker extends Notifier<WorldPoint?> {
  bool _disposed = false;

  @override
  WorldPoint? build() {
    ref.onDispose(() => _disposed = true);
    return null;
  }

  /// Records a position reported by the engine.
  void record(double x, double y) {
    if (_disposed) {
      return;
    }
    state = WorldPoint(x: x, y: y);
  }

  /// Forgets the position, used when leaving the world.
  ///
  /// Safe to call after disposal: the screen schedules this by microtask and
  /// the provider container may already be gone in tests.
  void clear() {
    if (_disposed) {
      return;
    }
    state = null;
  }
}

/// Snapshot waiting to be restored by the next game session.
final class PendingRestore extends Notifier<GameSaveSnapshot?> {
  @override
  GameSaveSnapshot? build() => null;

  /// Queues [snapshot] for the game screen.
  void set(GameSaveSnapshot snapshot) {
    state = snapshot;
  }

  /// Drops the queued snapshot.
  void clear() {
    state = null;
  }
}

final playerPositionProvider =
    NotifierProvider<PlayerPositionTracker, WorldPoint?>(
      PlayerPositionTracker.new,
    );

final pendingRestoreProvider =
    NotifierProvider<PendingRestore, GameSaveSnapshot?>(PendingRestore.new);

/// Region the current game session starts in.
///
/// A `Continue` starts in the region its snapshot was written in; a new game
/// starts in [AppConstants.initialRegionId]. It lives beside the pending
/// restore it derives from, which keeps the save feature from importing the
/// provider file that already imports this one.
///
/// The region is captured once and does not follow [pendingRestoreProvider]: the
/// game screen clears the snapshot as soon as it starts restoring, and the
/// session must keep playing the region it was started in.
final initialRegionIdProvider = NotifierProvider<InitialRegionId, String>(
  InitialRegionId.new,
);

/// Holds the region the mounted session loads.
final class InitialRegionId extends Notifier<String> {
  @override
  String build() =>
      ref.read(pendingRestoreProvider)?.regionId ??
      AppConstants.initialRegionId;

  /// Re-reads the queued snapshot, used when `Continue` or a new game starts.
  void reset() => ref.invalidateSelf();

  /// Debug-only region jump. It replaces the mounted world on the next build.
  void warp(String regionId) {
    if (regionId.trim().isEmpty) {
      throw ArgumentError.value(regionId, 'regionId', 'must not be empty');
    }
    state = regionId;
  }
}

/// Whether the primary slot holds a save, used by `HomeScreen`.
final hasSaveProvider = FutureProvider<bool>(
  (ref) =>
      ref.watch(saveRepositoryProvider).hasSave(AppConstants.primarySaveSlot),
  retry: (retryCount, error) => null,
);

/// Writes and restores the single local save slot.
///
/// Saving captures what exists today: region identity, the player's world
/// position, the carried item ids with quantities and quest progress. Nothing is
/// sent off the device, so the game stays playable offline.
final class SaveController extends Notifier<SaveStatus> {
  /// Wait applied to an automatic save before it is written.
  ///
  /// Several state changes often happen together (a dialogue line, the item it
  /// awards, the quest step it completes), so the timer coalesces them into one
  /// write instead of three.
  static const Duration autosaveDebounce = Duration(milliseconds: 400);

  bool _disposed = false;

  /// Pending debounce timer, replaced by each new automatic request.
  Timer? _autosaveTimer;

  /// Callers waiting for the next automatic write to finish.
  final List<Completer<void>> _autosaveWaiters = <Completer<void>>[];

  /// Serialises every write so two saves never interleave.
  Future<void> _writes = Future<void>.value();

  /// Content of the last successful write, used to skip no-op autosaves.
  GameSaveSnapshot? _lastWritten;

  @override
  SaveStatus build() {
    ref.onDispose(() {
      _disposed = true;
      _autosaveTimer?.cancel();
      _autosaveTimer = null;
      for (final waiter in _autosaveWaiters) {
        if (!waiter.isCompleted) {
          waiter.complete();
        }
      }
      _autosaveWaiters.clear();
    });
    return const SaveStatus();
  }

  /// Persists the current region, position, inventory and quest progress.
  ///
  /// Reports [SavePhase.failed] with the failure message when the world is not
  /// loaded yet or the write fails; it never throws into the widget tree.
  Future<void> saveNow() => _enqueue(manual: true);

  /// Requests an automatic save after [delay].
  ///
  /// A newer request replaces the pending timer, so a burst of changes writes
  /// once when the game settles. The returned future completes when that write
  /// (or its no-op decision) is done, which lets tests await it directly.
  Future<void> requestAutosave({Duration delay = autosaveDebounce}) {
    if (_disposed) {
      return Future<void>.value();
    }
    final waiter = Completer<void>();
    _autosaveWaiters.add(waiter);
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(delay, _drainAutosave);
    return waiter.future;
  }

  /// Writes the current state at once, for a lifecycle pause or app exit.
  ///
  /// Pending debounced requests are completed by this write instead of waiting
  /// for a timer that may never fire.
  Future<void> flushAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    final waiters = List<Completer<void>>.of(_autosaveWaiters);
    _autosaveWaiters.clear();
    return _enqueue(manual: false).whenComplete(() {
      for (final waiter in waiters) {
        if (!waiter.isCompleted) {
          waiter.complete();
        }
      }
    });
  }

  void _drainAutosave() {
    _autosaveTimer = null;
    final waiters = List<Completer<void>>.of(_autosaveWaiters);
    _autosaveWaiters.clear();
    unawaited(
      _enqueue(manual: false).whenComplete(() {
        for (final waiter in waiters) {
          if (!waiter.isCompleted) {
            waiter.complete();
          }
        }
      }),
    );
  }

  /// Queues one write behind every earlier write and returns when it is done.
  Future<void> _enqueue({required bool manual}) {
    final done = Completer<void>();
    // One unexpected error must not stop every later save: the chain is
    // always kept alive, while the failing call still reports through [state].
    _writes = _writes
        .then((_) async {
          try {
            await _performSave(manual: manual);
          } finally {
            if (!done.isCompleted) {
              done.complete();
            }
          }
        })
        .then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return done.future;
  }

  Future<void> _performSave({required bool manual}) async {
    if (_disposed) {
      return;
    }
    final position = ref.read(playerPositionProvider);
    // The engine reports the region it is really in; the authored default is
    // only used before the first `RegionChanged` arrives.
    final regionId =
        ref.read(currentRegionIdProvider) ?? AppConstants.initialRegionId;
    if (position == null) {
      // A world that has not reported its player yet has nothing consistent to
      // persist. Automatic saves stay silent about it; a manual save explains.
      if (manual) {
        state = const SaveStatus(
          phase: SavePhase.failed,
          message: 'The world is not ready to save yet.',
        );
      }
      return;
    }

    final inventory = ref.read(inventoryControllerProvider);
    final questProgress = ref
        .read(questControllerProvider)
        .progressByQuestId
        .values;
    final defeatedEnemyIds =
        ref.read(defeatedEnemyPlacementIdsProvider).toList(growable: false)
          ..sort();
    final collectedPickupIds =
        ref.read(collectedPickupIdsProvider).toList(growable: false)..sort();
    final solvedPuzzleIds =
        ref
            .read(puzzleControllerProvider)
            .solvedPuzzleIds
            .toList(growable: false)
          ..sort();
    final snapshot = GameSaveSnapshot(
      schemaVersion: AppConstants.saveSchemaVersion,
      slotId: AppConstants.primarySaveSlot,
      regionId: regionId,
      playerX: position.x,
      playerY: position.y,
      inventoryItems: <SaveItemEntry>[
        for (final stack in inventory.stacks)
          SaveItemEntry(itemId: stack.item.id, quantity: stack.quantity),
      ],
      quests: <SaveQuestEntry>[
        for (final progress in questProgress) _toSaveEntry(progress),
      ],
      defeatedEnemyIds: defeatedEnemyIds,
      coins: inventory.coins,
      collectedPickupIds: collectedPickupIds,
      solvedPuzzleIds: solvedPuzzleIds,
      partyMemberIds: <String>[
        if (ref.read(guardianRecruitedProvider))
          GameSaveSnapshot.guardianMemberId,
      ],
      updatedAtUtc: DateTime.now().toUtc(),
    );

    // Writing the same content again costs disk time and buys nothing, so an
    // automatic save stops here. A manual save always writes.
    final last = _lastWritten;
    if (!manual && last != null && _sameContent(last, snapshot)) {
      return;
    }

    state = const SaveStatus(phase: SavePhase.saving);
    try {
      await ref.read(saveRepositoryProvider).save(snapshot);
      _lastWritten = snapshot;
      try {
        final envelope = SaveEnvelopeCodec.encode(
          snapshot,
          key: SaveEnvelopeCodec.defaultEncryptionKey,
        );
        await ref.read(offlineSyncRepositoryProvider).enqueueSaveSync(envelope);
        await ref
            .read(cloudSyncControllerProvider.notifier)
            .refreshPendingCount();
      } on Object catch (_) {
        // Offline queuing must never fail a local save.
      }
      if (_disposed) {
        return;
      }
      state = SaveStatus(
        phase: SavePhase.saved,
        savedAtUtc: snapshot.updatedAtUtc,
      );
      ref.invalidate(hasSaveProvider);
    } on AppFailure catch (failure) {
      if (_disposed) {
        return;
      }
      state = SaveStatus(phase: SavePhase.failed, message: failure.message);
    }
  }

  /// Loads the primary slot for the next game session.
  ///
  /// Returns `false` when there is nothing to continue or the save could not be
  /// read, in which case [state] carries the failure message.
  Future<bool> prepareContinue() async {
    try {
      final snapshot = await ref
          .read(saveRepositoryProvider)
          .load(AppConstants.primarySaveSlot);
      if (snapshot == null) {
        return false;
      }
      ref.read(pendingRestoreProvider.notifier).set(snapshot);
      ref.read(initialRegionIdProvider.notifier).reset();
      return true;
    } on AppFailure catch (failure) {
      if (_disposed) {
        return false;
      }
      state = SaveStatus(phase: SavePhase.failed, message: failure.message);
      return false;
    }
  }

  /// Clears the slot so a new game never resumes the previous journey.
  ///
  /// Quest progress is reset here as well: quest state is application-scoped,
  /// so without this a fresh world would inherit the previous run's completed
  /// objectives. A failed delete is reported in [state] but does not stop the
  /// new game, because the next save overwrites the slot anyway.
  Future<void> startNewGame() async {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _lastWritten = null;
    ref.read(pendingRestoreProvider.notifier).clear();
    ref.read(initialRegionIdProvider.notifier).reset();
    ref.read(currentRegionIdProvider.notifier).clear();
    ref.read(questControllerProvider.notifier).reset();
    ref.read(defeatedEnemyPlacementIdsProvider.notifier).clear();
    ref.read(collectedPickupIdsProvider.notifier).clear();
    ref.read(puzzleControllerProvider.notifier).resetAll();
    ref.read(guardianRecruitedProvider.notifier).setRecruited(false);
    ref.read(inventoryControllerProvider.notifier).reset();
    try {
      await ref
          .read(saveRepositoryProvider)
          .delete(AppConstants.primarySaveSlot);
      ref.invalidate(hasSaveProvider);
    } on AppFailure catch (failure) {
      if (_disposed) {
        return;
      }
      state = SaveStatus(phase: SavePhase.failed, message: failure.message);
    }
  }

  /// Whether two snapshots hold the same game state.
  ///
  /// The write timestamp is deliberately ignored: it changes on every write and
  /// says nothing about whether progress moved.
  static bool _sameContent(GameSaveSnapshot a, GameSaveSnapshot b) {
    return a.schemaVersion == b.schemaVersion &&
        a.regionId == b.regionId &&
        a.playerX == b.playerX &&
        a.playerY == b.playerY &&
        a.coins == b.coins &&
        _sameList(a.inventoryItems, b.inventoryItems) &&
        _sameList(a.quests, b.quests) &&
        _sameList(a.defeatedEnemyIds, b.defeatedEnemyIds) &&
        _sameList(a.collectedPickupIds, b.collectedPickupIds) &&
        _sameList(a.solvedPuzzleIds, b.solvedPuzzleIds) &&
        _sameList(a.partyMemberIds, b.partyMemberIds);
  }

  static bool _sameList<T>(List<T> a, List<T> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) {
        return false;
      }
    }
    return true;
  }
}

SaveQuestEntry _toSaveEntry(QuestProgress progress) => SaveQuestEntry(
  questId: progress.questId,
  status: progress.status.name,
  stepIndex: progress.stepIndex,
);

final saveControllerProvider = NotifierProvider<SaveController, SaveStatus>(
  SaveController.new,
);
