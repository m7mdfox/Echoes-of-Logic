import 'circuit_cell.dart';
import 'circuit_evaluation.dart';
import 'circuit_evaluator.dart';
import 'circuit_piece_type.dart';
import 'placed_piece.dart';

/// Immutable, validated grid circuit puzzle loaded from authored content.
///
/// Pure Dart: the puzzle owns its grid dimensions, fixed cells and placeable
/// inventory. Evaluation is pure so tests can solve or fail a puzzle without UI
/// or Flame.
final class PuzzleDefinition {
  PuzzleDefinition({
    required String id,
    required String title,
    required String description,
    required this.rows,
    required this.cols,
    required Iterable<CircuitCell> cells,
    Map<CircuitPieceType, int> inventory = const <CircuitPieceType, int>{},
  }) : id = id.trim(),
       title = title.trim(),
       description = description.trim(),
       inventory = Map<CircuitPieceType, int>.unmodifiable(inventory),
       _cells = List<CircuitCell>.unmodifiable(cells) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be empty');
    }
    if (this.description.isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'must not be empty',
      );
    }
    if (rows < 1) {
      throw ArgumentError.value(rows, 'rows', 'must be at least 1');
    }
    if (cols < 1) {
      throw ArgumentError.value(cols, 'cols', 'must be at least 1');
    }
    final cellByCoordinate = <CircuitCoordinate, CircuitCell>{};
    var sourceCount = 0;
    var targetCount = 0;
    for (final cell in _cells) {
      if (cell.row >= rows || cell.col >= cols) {
        throw ArgumentError.value(
          (cell.row, cell.col),
          'cells',
          'must lie within the grid bounds',
        );
      }
      final coordinate = (cell.row, cell.col);
      if (!cellByCoordinate.containsKey(coordinate)) {
        cellByCoordinate[coordinate] = cell;
      } else {
        throw ArgumentError.value(
          coordinate,
          'cells',
          'must not contain duplicate cell coordinates',
        );
      }
      if (cell.isSource) {
        sourceCount++;
      }
      if (cell.isTarget) {
        targetCount++;
      }
    }
    if (sourceCount != 1) {
      throw ArgumentError.value(
        sourceCount,
        'cells',
        'must contain exactly one source cell',
      );
    }
    if (targetCount != 1) {
      throw ArgumentError.value(
        targetCount,
        'cells',
        'must contain exactly one target cell',
      );
    }
    for (final entry in this.inventory.entries) {
      if (entry.value < 0) {
        throw ArgumentError.value(
          entry.value,
          'inventory',
          'quantities must not be negative',
        );
      }
    }
    _cellByCoordinate = Map<CircuitCoordinate, CircuitCell>.unmodifiable(
      cellByCoordinate,
    );
  }

  /// Stable identity used by interaction zones and save data.
  final String id;

  /// Player-facing puzzle name.
  final String title;

  /// Short player-facing description of the puzzle goal.
  final String description;

  /// Number of grid rows.
  final int rows;

  /// Number of grid columns.
  final int cols;

  /// Authored vocabulary of placeable pieces and their quantities.
  final Map<CircuitPieceType, int> inventory;

  final List<CircuitCell> _cells;
  late final Map<CircuitCoordinate, CircuitCell> _cellByCoordinate;

  /// Authored non-empty cells. Missing coordinates default to empty slots.
  List<CircuitCell> get cells => _cells;

  /// The cell at ([row], [col]), or `null` when the slot is implicitly empty.
  CircuitCell? cellAt(int row, int col) => _cellByCoordinate[(row, col)];

  /// The single source cell.
  CircuitCell get sourceCell => _cells.firstWhere((cell) => cell.isSource);

  /// The single target cell.
  CircuitCell get targetCell => _cells.firstWhere((cell) => cell.isTarget);

  /// Signal emitted by the source.
  int get baseSignal => sourceCell.baseSignal!;

  /// Signal required by the target.
  int get targetSignal => targetCell.targetSignal!;

  /// Evaluates [placedPieces] against this grid.
  CircuitEvaluation evaluate(
    Map<CircuitCoordinate, PlacedPiece> placedPieces,
  ) => const CircuitEvaluator().evaluate(this, placedPieces);

  @override
  String toString() => 'PuzzleDefinition($id, ${rows}x$cols)';
}
