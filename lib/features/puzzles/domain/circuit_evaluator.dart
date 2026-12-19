import 'circuit_evaluation.dart';
import 'direction.dart';
import 'placed_piece.dart';
import 'puzzle_definition.dart';

/// Pure evaluator for grid circuit puzzles.
///
/// Traces touching open sides from the source cell, tracks visited cells so
/// loops never hang, collects the powered cells for the UI glow, and sums
/// modifier deltas along the path that reaches the target.
final class CircuitEvaluator {
  const CircuitEvaluator();

  CircuitEvaluation evaluate(
    PuzzleDefinition puzzle,
    Map<CircuitCoordinate, PlacedPiece> placedPieces,
  ) {
    final source = puzzle.sourceCell;
    final target = puzzle.targetCell;
    final sourceCoord = (source.row, source.col);
    final targetCoord = (target.row, target.col);

    final visited = <CircuitCoordinate>{sourceCoord};
    final parent = <CircuitCoordinate, CircuitCoordinate>{};
    final queue = <CircuitCoordinate>[sourceCoord];
    for (var head = 0; head < queue.length; head++) {
      final current = queue[head];
      final currentSides = _openSidesAt(
        puzzle,
        current.$1,
        current.$2,
        placedPieces,
      );
      for (final direction in currentSides) {
        final nextRow = current.$1 + direction.rowDelta;
        final nextCol = current.$2 + direction.colDelta;
        if (nextRow < 0 ||
            nextRow >= puzzle.rows ||
            nextCol < 0 ||
            nextCol >= puzzle.cols) {
          continue;
        }
        final next = (nextRow, nextCol);
        if (visited.contains(next)) {
          continue;
        }
        final nextCell = puzzle.cellAt(nextRow, nextCol);
        if (nextCell != null && nextCell.isObstacle) {
          continue;
        }
        final nextSides = _openSidesAt(puzzle, nextRow, nextCol, placedPieces);
        if (!nextSides.contains(direction.opposite)) {
          continue;
        }
        visited.add(next);
        parent[next] = current;
        queue.add(next);
      }
    }

    final reachedTarget = visited.contains(targetCoord);
    var actualSignal = source.baseSignal!;
    if (reachedTarget) {
      CircuitCoordinate? cursor = targetCoord;
      while (cursor != null) {
        final cell = puzzle.cellAt(cursor.$1, cursor.$2);
        if (cell != null && cell.isFixedPiece) {
          actualSignal += cell.signalDelta ?? 0;
        }
        if (cursor == sourceCoord) {
          break;
        }
        cursor = parent[cursor];
      }
    }

    return CircuitEvaluation(
      isConnected: reachedTarget,
      actualSignal: actualSignal,
      targetSignal: target.targetSignal!,
      poweredCells: visited,
      reachedTarget: reachedTarget,
    );
  }

  /// Open sides at ([row], [col]) from fixed cells or placed pieces.
  Set<Direction> _openSidesAt(
    PuzzleDefinition puzzle,
    int row,
    int col,
    Map<CircuitCoordinate, PlacedPiece> placedPieces,
  ) {
    final cell = puzzle.cellAt(row, col);
    if (cell == null || cell.isEmpty) {
      return placedPieces[(row, col)]?.openSides ?? const <Direction>{};
    }
    if (cell.isObstacle) {
      return const <Direction>{};
    }
    return cell.sides;
  }
}
