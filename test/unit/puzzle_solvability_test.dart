import 'dart:io';
import 'dart:math';

import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_cell.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_evaluation.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/direction.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/navigation_station_solutions.dart';

List<PuzzleDefinition> _authoredPuzzles() {
  final puzzles = <PuzzleDefinition>[];
  for (final id in navigationStationPuzzleIds) {
    final source = File('assets/game_data/puzzles/$id.json').readAsStringSync();
    puzzles.addAll(const PuzzleDefinitionJsonCodec().decode(source));
  }
  return puzzles;
}

class _CellOption {
  _CellOption(this.piece, this.sides, this.remaining, this.delta);

  final PlacedPiece? piece;
  final Set<Direction> sides;
  final Map<CircuitPieceType, int> remaining;
  final int delta;
}

String _placementKey(Map<CircuitCoordinate, PlacedPiece> placement) {
  final entries =
      placement.entries
          .map((entry) => '${entry.key.$1},${entry.key.$2}:${entry.value}')
          .toList()
        ..sort();
  return entries.join('|');
}

/// Enumerates solved placements by searching simple start-to-goal paths.
///
/// A path only uses cells reachable through touching open sides. At every
/// empty cell it tries every inventory piece and rotation that has the
/// incoming side, and it deducts the piece from the remaining inventory. A
/// candidate is accepted only when the authored puzzle's own evaluator also
/// reports it as solved.
List<Map<CircuitCoordinate, PlacedPiece>> _findSolutions(
  PuzzleDefinition puzzle,
) {
  final source = puzzle.sourceCell;
  final target = puzzle.targetCell;
  final sourceCoord = (source.row, source.col);
  final targetCoord = (target.row, target.col);
  final solutions = <Map<CircuitCoordinate, PlacedPiece>>[];
  final seen = <String>{};
  final inventory = <CircuitPieceType, int>{
    for (final entry in puzzle.inventory.entries) entry.key: entry.value,
  };

  void explore(
    CircuitCoordinate coord,
    Direction? incomingSide,
    Map<CircuitCoordinate, PlacedPiece> placed,
    Map<CircuitPieceType, int> remaining,
    Set<CircuitCoordinate> visited,
    int delta,
  ) {
    final cell = puzzle.cellAt(coord.$1, coord.$2);
    final options = <_CellOption>[];
    if (cell == null || cell.isEmpty) {
      if (incomingSide == null) {
        return;
      }
      for (final type in CircuitPieceType.values) {
        if ((remaining[type] ?? 0) <= 0) {
          continue;
        }
        final attemptedSideSets = <String>{};
        for (var rotation = 0; rotation < 4; rotation++) {
          final sides = type.sidesAt(rotation);
          if (!sides.contains(incomingSide)) {
            continue;
          }
          final key = (sides.map((d) => d.name).toList()..sort()).join(',');
          if (!attemptedSideSets.add(key)) {
            continue;
          }
          options.add(
            _CellOption(
              PlacedPiece(type: type, rotationQuarterTurns: rotation),
              sides,
              <CircuitPieceType, int>{...remaining, type: remaining[type]! - 1},
              delta,
            ),
          );
        }
      }
    } else {
      if (incomingSide != null && !cell.sides.contains(incomingSide)) {
        return;
      }
      options.add(
        _CellOption(
          null,
          cell.sides,
          remaining,
          delta + (cell.isFixedPiece ? (cell.signalDelta ?? 0) : 0),
        ),
      );
    }

    for (final option in options) {
      final nextPlaced = option.piece == null
          ? placed
          : <CircuitCoordinate, PlacedPiece>{...placed, coord: option.piece!};
      for (final exit in option.sides) {
        final nextRow = coord.$1 + exit.rowDelta;
        final nextCol = coord.$2 + exit.colDelta;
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
        if (next == targetCoord) {
          if (!target.sides.contains(exit.opposite)) {
            continue;
          }
          if (source.baseSignal! + option.delta != target.targetSignal!) {
            continue;
          }
          final key = _placementKey(nextPlaced);
          if (!seen.add(key)) {
            continue;
          }
          if (puzzle.evaluate(nextPlaced).isSolved) {
            solutions.add(nextPlaced);
          }
          continue;
        }
        explore(
          next,
          exit.opposite,
          nextPlaced,
          option.remaining,
          <CircuitCoordinate>{...visited, next},
          option.delta,
        );
      }
    }
  }

  explore(
    sourceCoord,
    null,
    const <CircuitCoordinate, PlacedPiece>{},
    inventory,
    <CircuitCoordinate>{sourceCoord},
    0,
  );
  return solutions;
}

class _IndependentResult {
  _IndependentResult(this.reached, this.powered, this.signal);

  final bool reached;
  final Set<CircuitCoordinate> powered;
  final int signal;
}

/// Explicit BFS connectivity check that does not call the game evaluator.
_IndependentResult _independentEvaluate(
  PuzzleDefinition puzzle,
  Map<CircuitCoordinate, PlacedPiece> placed,
) {
  Set<Direction> sidesAt(int row, int col) {
    final cell = puzzle.cellAt(row, col);
    if (cell == null || cell.isEmpty) {
      return placed[(row, col)]?.openSides ?? const <Direction>{};
    }
    if (cell.isObstacle) {
      return const <Direction>{};
    }
    return cell.sides;
  }

  final sourceCoord = (puzzle.sourceCell.row, puzzle.sourceCell.col);
  final targetCoord = (puzzle.targetCell.row, puzzle.targetCell.col);
  final visited = <CircuitCoordinate>{sourceCoord};
  final parent = <CircuitCoordinate, CircuitCoordinate>{};
  final queue = <CircuitCoordinate>[sourceCoord];
  for (var head = 0; head < queue.length; head++) {
    final current = queue[head];
    for (final direction in sidesAt(current.$1, current.$2)) {
      final row = current.$1 + direction.rowDelta;
      final col = current.$2 + direction.colDelta;
      if (row < 0 || row >= puzzle.rows || col < 0 || col >= puzzle.cols) {
        continue;
      }
      final next = (row, col);
      if (visited.contains(next)) {
        continue;
      }
      final cell = puzzle.cellAt(row, col);
      if (cell != null && cell.isObstacle) {
        continue;
      }
      final nextSides = sidesAt(row, col);
      if (!nextSides.contains(direction.opposite)) {
        continue;
      }
      visited.add(next);
      parent[next] = current;
      queue.add(next);
    }
  }
  final reached = visited.contains(targetCoord);
  var signal = puzzle.baseSignal;
  if (reached) {
    CircuitCoordinate? cursor = targetCoord;
    while (cursor != null) {
      final cell = puzzle.cellAt(cursor.$1, cursor.$2);
      if (cell != null && cell.isFixedPiece) {
        signal += cell.signalDelta ?? 0;
      }
      if (cursor == sourceCoord) {
        break;
      }
      cursor = parent[cursor];
    }
  }
  return _IndependentResult(reached, visited, signal);
}

PuzzleDefinition _linePuzzle({
  Map<CircuitPieceType, int> inventory = const <CircuitPieceType, int>{
    CircuitPieceType.straight: 2,
  },
  int cols = 4,
  int targetSignal = 2,
}) => PuzzleDefinition(
  id: 'line',
  title: 'Line',
  description: 'Connect the line',
  rows: 1,
  cols: cols,
  inventory: inventory,
  cells: <CircuitCell>[
    CircuitCell.source(
      row: 0,
      col: 0,
      exits: const <Direction>[Direction.east],
      baseSignal: 2,
    ),
    CircuitCell.target(
      row: 0,
      col: cols - 1,
      entries: const <Direction>[Direction.west],
      targetSignal: targetSignal,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Authored pipe puzzles are truly solvable', () {
    test('the solvable-path search finds a solution for every puzzle', () {
      final puzzles = _authoredPuzzles();
      expect(puzzles.map((puzzle) => puzzle.id), navigationStationPuzzleIds);
      for (final puzzle in puzzles) {
        final solutions = _findSolutions(puzzle);
        expect(
          solutions,
          isNotEmpty,
          reason: '${puzzle.id} has no start-to-goal path',
        );
        for (final solution in solutions) {
          final used = <CircuitPieceType, int>{};
          for (final entry in solution.entries) {
            final cell = puzzle.cellAt(entry.key.$1, entry.key.$2);
            expect(
              cell == null || cell.isEmpty,
              isTrue,
              reason: '${puzzle.id} placed a piece on a fixed cell',
            );
            used[entry.value.type] = (used[entry.value.type] ?? 0) + 1;
          }
          for (final type in CircuitPieceType.values) {
            expect(
              used[type] ?? 0,
              lessThanOrEqualTo(puzzle.inventory[type] ?? 0),
              reason: '${puzzle.id} used too many ${type.name} pieces',
            );
          }
          final evaluation = puzzle.evaluate(solution);
          expect(evaluation.isSolved, isTrue);
          expect(evaluation.isConnected, isTrue);
          expect(evaluation.reachedTarget, isTrue);
          expect(evaluation.actualSignal, puzzle.targetSignal);
        }
      }
    });

    test('the shortest solution uses the available piece count', () {
      for (final puzzle in _authoredPuzzles()) {
        final solutions = _findSolutions(puzzle);
        final available = puzzle.inventory.values.fold<int>(
          0,
          (sum, count) => sum + count,
        );
        final shortest = solutions
            .map((solution) => solution.length)
            .reduce(min);
        final longest = solutions
            .map((solution) => solution.length)
            .reduce(max);
        // Every solution must fit the authored stock.
        expect(shortest, lessThanOrEqualTo(available));
        expect(longest, lessThanOrEqualTo(available));
        // The authored puzzles are built to consume their full inventory.
        expect(
          shortest,
          available,
          reason: '${puzzle.id} can be solved with fewer pieces than authored',
        );
      }
    });

    test('removing any pipe from a solution breaks the connection', () {
      for (final puzzle in _authoredPuzzles()) {
        final solution = _findSolutions(puzzle).first;
        for (final coordinate in solution.keys) {
          final broken = Map<CircuitCoordinate, PlacedPiece>.of(solution)
            ..remove(coordinate);
          final evaluation = puzzle.evaluate(broken);
          expect(
            evaluation.isSolved,
            isFalse,
            reason: '${puzzle.id} stayed solved without $coordinate',
          );
        }
      }
    });

    test('a wrong rotation on the authored solution is not solved', () {
      final puzzles = _authoredPuzzles();
      for (var index = 0; index < puzzles.length; index++) {
        final puzzle = puzzles[index];
        final solution = <CircuitCoordinate, PlacedPiece>{
          for (final (type, row, col, rotation)
              in navigationStationSolutions[index])
            (row, col): PlacedPiece(type: type, rotationQuarterTurns: rotation),
        };
        expect(puzzle.evaluate(solution).isSolved, isTrue);
        for (final coordinate in solution.keys) {
          final piece = solution[coordinate]!;
          // A cross has the same four sides in every rotation.
          if (piece.type == CircuitPieceType.cross) {
            continue;
          }
          final rotated = <CircuitCoordinate, PlacedPiece>{
            ...solution,
            coordinate: piece.rotatedClockwise(),
          };
          expect(
            puzzle.evaluate(rotated).isSolved,
            isFalse,
            reason: '${puzzle.id} stayed solved with $coordinate rotated',
          );
        }
      }
    });

    test('insufficient inventory makes the puzzle unsolvable', () {
      for (final puzzle in _authoredPuzzles()) {
        final reduced = PuzzleDefinition(
          id: '${puzzle.id}_reduced',
          title: puzzle.title,
          description: puzzle.description,
          rows: puzzle.rows,
          cols: puzzle.cols,
          cells: puzzle.cells,
          inventory: <CircuitPieceType, int>{
            for (final entry in puzzle.inventory.entries)
              entry.key: entry.value == 0 ? 0 : entry.value - 1,
          },
        );
        expect(
          _findSolutions(reduced),
          isEmpty,
          reason: '${puzzle.id} stayed solvable with one fewer piece',
        );
      }

      final shortLine = _linePuzzle(
        cols: 3,
        inventory: const <CircuitPieceType, int>{},
      );
      expect(_findSolutions(shortLine), isEmpty);

      final enoughLine = _linePuzzle(
        cols: 3,
        inventory: const <CircuitPieceType, int>{CircuitPieceType.straight: 1},
      );
      expect(_findSolutions(enoughLine), isNotEmpty);
    });

    test('an empty or partially connected board never reports victory', () {
      for (final puzzle in _authoredPuzzles()) {
        final empty = puzzle.evaluate(const <CircuitCoordinate, PlacedPiece>{});
        expect(empty.isConnected, isFalse);
        expect(empty.isSolved, isFalse);
      }

      final line = _linePuzzle();
      final onlyFirst = line.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
      });
      expect(onlyFirst.isConnected, isFalse);
      expect(onlyFirst.isSolved, isFalse);

      final disconnected = line.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
        (0, 2): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 0,
        ),
      });
      expect(disconnected.isConnected, isFalse);
      expect(disconnected.isSolved, isFalse);

      final wrongSignal =
          _linePuzzle(
            inventory: const <CircuitPieceType, int>{
              CircuitPieceType.straight: 2,
            },
            targetSignal: 3,
          ).evaluate(<CircuitCoordinate, PlacedPiece>{
            (0, 1): PlacedPiece(
              type: CircuitPieceType.straight,
              rotationQuarterTurns: 1,
            ),
            (0, 2): PlacedPiece(
              type: CircuitPieceType.straight,
              rotationQuarterTurns: 1,
            ),
          });
      expect(wrongSignal.isConnected, isTrue);
      expect(wrongSignal.actualSignal, 2);
      expect(wrongSignal.isSolved, isFalse);
    });

    test('rotation changes connectivity as expected', () {
      final line = _linePuzzle(
        cols: 3,
        inventory: const <CircuitPieceType, int>{CircuitPieceType.straight: 1},
      );
      for (final rotation in <int>[0, 2]) {
        final evaluation = line.evaluate(<CircuitCoordinate, PlacedPiece>{
          (0, 1): PlacedPiece(
            type: CircuitPieceType.straight,
            rotationQuarterTurns: rotation,
          ),
        });
        expect(evaluation.isConnected, isFalse, reason: 'rotation $rotation');
      }
      for (final rotation in <int>[1, 3]) {
        final evaluation = line.evaluate(<CircuitCoordinate, PlacedPiece>{
          (0, 1): PlacedPiece(
            type: CircuitPieceType.straight,
            rotationQuarterTurns: rotation,
          ),
        });
        expect(evaluation.isConnected, isTrue, reason: 'rotation $rotation');
        expect(evaluation.isSolved, isTrue, reason: 'rotation $rotation');
      }

      final corner = _linePuzzle(
        cols: 3,
        inventory: const <CircuitPieceType, int>{CircuitPieceType.corner: 1},
      );
      for (var rotation = 0; rotation < 4; rotation++) {
        final sides = CircuitPieceType.corner.sidesAt(rotation);
        final evaluation = corner.evaluate(<CircuitCoordinate, PlacedPiece>{
          (0, 1): PlacedPiece(
            type: CircuitPieceType.corner,
            rotationQuarterTurns: rotation,
          ),
        });
        expect(
          evaluation.isConnected,
          sides.contains(Direction.west) && sides.contains(Direction.east),
          reason: 'corner rotation $rotation',
        );
      }
    });
  });

  group('Evaluator agrees with independent connectivity checks', () {
    test('random placements never produce false victory or wrong paths', () {
      final random = Random(20261219);
      for (final puzzle in _authoredPuzzles()) {
        final placeable = <CircuitCoordinate>[];
        for (var row = 0; row < puzzle.rows; row++) {
          for (var col = 0; col < puzzle.cols; col++) {
            final cell = puzzle.cellAt(row, col);
            if (cell == null || cell.isEmpty) {
              placeable.add((row, col));
            }
          }
        }
        final pool = <CircuitPieceType>[];
        for (final entry in puzzle.inventory.entries) {
          for (var i = 0; i < entry.value; i++) {
            pool.add(entry.key);
          }
        }

        for (var iteration = 0; iteration < 300; iteration++) {
          final shuffledCells = List<CircuitCoordinate>.of(placeable)
            ..shuffle(random);
          final shuffledTypes = List<CircuitPieceType>.of(pool)
            ..shuffle(random);
          final count = random.nextInt(pool.length + 1);
          final placed = <CircuitCoordinate, PlacedPiece>{};
          for (var index = 0; index < count; index++) {
            placed[shuffledCells[index]] = PlacedPiece(
              type: shuffledTypes[index],
              rotationQuarterTurns: random.nextInt(4),
            );
          }

          final actual = puzzle.evaluate(placed);
          final independent = _independentEvaluate(puzzle, placed);
          expect(actual.isConnected, independent.reached);
          expect(actual.reachedTarget, independent.reached);
          expect(actual.poweredCells, independent.powered);
          expect(actual.actualSignal, independent.signal);
          expect(
            actual.isSolved,
            independent.reached && independent.signal == puzzle.targetSignal,
          );
        }
      }
    });
  });
}
