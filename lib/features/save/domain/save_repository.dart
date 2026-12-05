import 'game_save_snapshot.dart';

/// Persistence contract for local save slots.
///
/// Implementations live in `lib/data/repositories/` and translate storage
/// exceptions into `StorageFailure`. Callers depend on this interface, so tests
/// substitute an in-memory fake and a future cloud layer can wrap it without
/// touching the save controller.
abstract interface class SaveRepository {
  /// The snapshot in [slotId], or `null` when that slot has never been saved.
  Future<GameSaveSnapshot?> load(String slotId);

  /// Writes [GameSaveSnapshot] into its own slot, replacing any previous value.
  Future<void> save(GameSaveSnapshot snapshot);

  /// Removes [slotId]; deleting an absent slot is not an error.
  Future<void> delete(String slotId);

  /// Whether [slotId] currently holds a save.
  Future<bool> hasSave(String slotId);
}
