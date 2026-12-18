import 'puzzle_definition.dart';

/// Source of authored puzzle definitions.
///
/// Implementations live in `lib/data/repositories/`; application code depends
/// only on this contract, so puzzle content can move without touching features.
abstract interface class PuzzleRepository {
  Future<List<PuzzleDefinition>> loadPuzzles();
}
