import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_repository.dart';

/// In-memory [SaveRepository] for widget and controller tests.
///
/// Set [failure] to make every call throw it, which is how failure mapping is
/// exercised without a real database.
final class FakeSaveRepository implements SaveRepository {
  FakeSaveRepository({this.failure});

  /// When non-null, every method throws this instead of succeeding.
  Object? failure;

  /// Snapshots by slot id.
  final Map<String, GameSaveSnapshot> slots = <String, GameSaveSnapshot>{};

  int saveCalls = 0;
  int deleteCalls = 0;

  @override
  Future<GameSaveSnapshot?> load(String slotId) async {
    _throwIfFailing();
    return slots[slotId];
  }

  @override
  Future<void> save(GameSaveSnapshot snapshot) async {
    saveCalls++;
    _throwIfFailing();
    slots[snapshot.slotId] = snapshot;
  }

  @override
  Future<void> delete(String slotId) async {
    deleteCalls++;
    _throwIfFailing();
    slots.remove(slotId);
  }

  @override
  Future<bool> hasSave(String slotId) async {
    _throwIfFailing();
    return slots.containsKey(slotId);
  }

  void _throwIfFailing() {
    final failure = this.failure;
    if (failure != null) {
      throw failure;
    }
  }
}
