import 'dart:io';

import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_cell.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_evaluation.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/direction.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:flutter_test/flutter_test.dart';

PuzzleDefinition _linePuzzle({
  int targetSignal = 2,
  int cols = 3,
  Iterable<CircuitCell> extraCells = const <CircuitCell>[],
  Map<CircuitPieceType, int> inventory = const <CircuitPieceType, int>{
    CircuitPieceType.straight: 1,
  },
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
    ...extraCells,
  ],
);

PuzzleDefinition _realPuzzle() {
  final source = File(
    'assets/game_data/puzzles/pathmere_navigation_station.json',
  ).readAsStringSync();
  return const PuzzleDefinitionJsonCodec().decode(source).single;
}

Map<CircuitCoordinate, PlacedPiece>
_realSolution() => <CircuitCoordinate, PlacedPiece>{
  (1, 1): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 2),
  (2, 1): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 0),
  (2, 2): PlacedPiece(type: CircuitPieceType.straight, rotationQuarterTurns: 1),
  (2, 3): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 3),
  (0, 3): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 1),
  (0, 4): PlacedPiece(type: CircuitPieceType.straight, rotationQuarterTurns: 1),
  (0, 5): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 2),
  (2, 5): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 0),
  (2, 6): PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 3),
};

void main() {
  group('Direction rotation math', () {
    test('rotates connector sides clockwise in quarter turns', () {
      expect(rotateSides(const <Direction>[Direction.north], 0), <Direction>{
        Direction.north,
      });
      expect(rotateSides(const <Direction>[Direction.north], 1), <Direction>{
        Direction.east,
      });
      expect(rotateSides(const <Direction>[Direction.north], 2), <Direction>{
        Direction.south,
      });
      expect(rotateSides(const <Direction>[Direction.north], 3), <Direction>{
        Direction.west,
      });
      expect(rotateSides(const <Direction>[Direction.north], 4), <Direction>{
        Direction.north,
      });
      expect(rotateSides(const <Direction>[Direction.north], -1), <Direction>{
        Direction.west,
      });
    });

    test('opposite side matches the touching neighbour edge', () {
      expect(Direction.north.opposite, Direction.south);
      expect(Direction.east.opposite, Direction.west);
      expect(Direction.south.opposite, Direction.north);
      expect(Direction.west.opposite, Direction.east);
    });

    test('piece types rotate their base sides', () {
      expect(CircuitPieceType.straight.sidesAt(1), <Direction>{
        Direction.east,
        Direction.west,
      });
      expect(CircuitPieceType.corner.sidesAt(1), <Direction>{
        Direction.east,
        Direction.south,
      });
      expect(CircuitPieceType.tJunction.sidesAt(0), hasLength(3));
      expect(CircuitPieceType.cross.sidesAt(2), hasLength(4));
      expect(() => CircuitPieceType.corner.sidesAt(4), throwsArgumentError);
      expect(() => CircuitPieceType.corner.sidesAt(-1), throwsArgumentError);
    });

    test('placed piece validates and rotates its quarter turns', () {
      final piece = PlacedPiece(
        type: CircuitPieceType.corner,
        rotationQuarterTurns: 3,
      );
      expect(piece.rotatedClockwise().rotationQuarterTurns, 0);
      expect(
        () =>
            PlacedPiece(type: CircuitPieceType.corner, rotationQuarterTurns: 4),
        throwsArgumentError,
      );
      expect(
        () => PlacedPiece(
          type: CircuitPieceType.corner,
          rotationQuarterTurns: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Circuit evaluation', () {
    test('connects edge to edge and solves when signals match', () {
      final puzzle = _linePuzzle();
      final evaluation = puzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
      });

      expect(evaluation.isConnected, isTrue);
      expect(evaluation.reachedTarget, isTrue);
      expect(evaluation.actualSignal, 2);
      expect(evaluation.targetSignal, 2);
      expect(evaluation.isSolved, isTrue);
      expect(evaluation.poweredCells, <CircuitCoordinate>{
        (0, 0),
        (0, 1),
        (0, 2),
      });
    });

    test('wrong piece rotation leaves the target disconnected', () {
      final puzzle = _linePuzzle();
      final evaluation = puzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 0,
        ),
      });

      expect(evaluation.isConnected, isFalse);
      expect(evaluation.reachedTarget, isFalse);
      expect(evaluation.actualSignal, 2);
      expect(evaluation.isSolved, isFalse);
      expect(evaluation.poweredCells, <CircuitCoordinate>{(0, 0)});
    });

    test('connected circuit with the wrong target signal is not solved', () {
      final puzzle = _linePuzzle(targetSignal: 3);
      final evaluation = puzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
      });

      expect(evaluation.isConnected, isTrue);
      expect(evaluation.actualSignal, 2);
      expect(evaluation.targetSignal, 3);
      expect(evaluation.isSolved, isFalse);
    });

    test('obstacles block placement and routing', () {
      final puzzle = _linePuzzle(
        extraCells: <CircuitCell>[CircuitCell.obstacle(row: 0, col: 1)],
      );
      final evaluation = puzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
      });

      expect(evaluation.isConnected, isFalse);
      expect(evaluation.poweredCells, <CircuitCoordinate>{(0, 0)});
      expect(evaluation.isSolved, isFalse);
    });

    test('boosters and drains add and subtract along the path', () {
      final puzzle = PuzzleDefinition(
        id: 'modifiers',
        title: 'Modifiers',
        description: 'Boost then drain',
        rows: 1,
        cols: 5,
        inventory: const <CircuitPieceType, int>{CircuitPieceType.straight: 1},
        cells: <CircuitCell>[
          CircuitCell.source(
            row: 0,
            col: 0,
            exits: const <Direction>[Direction.east],
            baseSignal: 2,
          ),
          CircuitCell.fixedPiece(
            row: 0,
            col: 1,
            sides: const <Direction>[Direction.west, Direction.east],
            signalDelta: 3,
          ),
          CircuitCell.fixedPiece(
            row: 0,
            col: 3,
            sides: const <Direction>[Direction.west, Direction.east],
            signalDelta: -1,
          ),
          CircuitCell.target(
            row: 0,
            col: 4,
            entries: const <Direction>[Direction.west],
            targetSignal: 4,
          ),
        ],
      );

      final evaluation = puzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 2): PlacedPiece(
          type: CircuitPieceType.straight,
          rotationQuarterTurns: 1,
        ),
      });

      expect(evaluation.isConnected, isTrue);
      expect(evaluation.actualSignal, 4);
      expect(evaluation.targetSignal, 4);
      expect(evaluation.isSolved, isTrue);
      expect(evaluation.poweredCells, hasLength(5));
    });

    test('loops terminate and still report the powered cells', () {
      final puzzle = _linePuzzle(cols: 3);
      final loopPuzzle = PuzzleDefinition(
        id: 'loop',
        title: 'Loop',
        description: 'Cycle back to the source',
        rows: 2,
        cols: 3,
        inventory: const <CircuitPieceType, int>{CircuitPieceType.corner: 3},
        cells: <CircuitCell>[
          CircuitCell.source(
            row: 0,
            col: 0,
            exits: const <Direction>[Direction.east, Direction.south],
            baseSignal: puzzle.baseSignal,
          ),
          CircuitCell.target(
            row: 0,
            col: 2,
            entries: const <Direction>[Direction.west],
            targetSignal: 2,
          ),
        ],
      );
      final evaluation = loopPuzzle.evaluate(<CircuitCoordinate, PlacedPiece>{
        (0, 1): PlacedPiece(
          type: CircuitPieceType.corner,
          rotationQuarterTurns: 2,
        ),
        (1, 1): PlacedPiece(
          type: CircuitPieceType.corner,
          rotationQuarterTurns: 3,
        ),
        (1, 0): PlacedPiece(
          type: CircuitPieceType.corner,
          rotationQuarterTurns: 0,
        ),
      });

      expect(evaluation.isConnected, isFalse);
      expect(evaluation.poweredCells, <CircuitCoordinate>{
        (0, 0),
        (0, 1),
        (1, 1),
        (1, 0),
      });
    });
  });

  group('PuzzleDefinition validation', () {
    List<CircuitCell> minimalCells() => <CircuitCell>[
      CircuitCell.source(
        row: 0,
        col: 0,
        exits: const <Direction>[Direction.east],
        baseSignal: 2,
      ),
      CircuitCell.target(
        row: 0,
        col: 2,
        entries: const <Direction>[Direction.west],
        targetSignal: 2,
      ),
    ];

    test('rejects invalid metadata and dimensions', () {
      expect(
        () => PuzzleDefinition(
          id: '',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: ' ',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: '',
          rows: 1,
          cols: 3,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 0,
          cols: 3,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 0,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
    });

    test('rejects out-of-bounds, duplicate and missing endpoint cells', () {
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 2,
          cells: minimalCells(),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: <CircuitCell>[
            ...minimalCells(),
            CircuitCell.obstacle(row: 0, col: 0),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: minimalCells().sublist(1),
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: <CircuitCell>[
            ...minimalCells(),
            CircuitCell.source(
              row: 0,
              col: 1,
              exits: const <Direction>[Direction.east],
              baseSignal: 2,
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => PuzzleDefinition(
          id: 'p',
          title: 'T',
          description: 'D',
          rows: 1,
          cols: 3,
          cells: minimalCells(),
          inventory: const <CircuitPieceType, int>{CircuitPieceType.corner: -1},
        ),
        throwsArgumentError,
      );
    });
  });

  group('Pathmere navigation station asset', () {
    test('declares source, target, modifiers, obstacles and inventory', () {
      final puzzle = _realPuzzle();

      expect(puzzle.id, 'pathmere_navigation_station');
      expect(puzzle.rows, 4);
      expect(puzzle.cols, 7);
      expect(puzzle.baseSignal, 2);
      expect(puzzle.targetSignal, 4);
      expect(puzzle.sourceCell.row, 1);
      expect(puzzle.sourceCell.col, 0);
      expect(puzzle.targetCell.row, 1);
      expect(puzzle.targetCell.col, 6);
      expect(puzzle.inventory[CircuitPieceType.straight], 2);
      expect(puzzle.inventory[CircuitPieceType.corner], 7);

      final obstacles = puzzle.cells.where((cell) => cell.isObstacle);
      expect(obstacles.length, 6);

      final modifiers = puzzle.cells
          .where((cell) => cell.isFixedPiece)
          .toList();
      expect(modifiers, hasLength(2));
      expect(modifiers.map((cell) => cell.signalDelta).toSet(), <int>{3, -1});
    });

    test('has a verified solution with exact inventory use', () {
      final puzzle = _realPuzzle();
      final solution = _realSolution();

      final evaluation = puzzle.evaluate(solution);

      expect(evaluation.isConnected, isTrue);
      expect(evaluation.reachedTarget, isTrue);
      expect(evaluation.actualSignal, 4);
      expect(evaluation.targetSignal, 4);
      expect(evaluation.isSolved, isTrue);
      expect(evaluation.poweredCells, hasLength(13));

      final used = <CircuitPieceType, int>{};
      for (final piece in solution.values) {
        used[piece.type] = (used[piece.type] ?? 0) + 1;
      }
      expect(used[CircuitPieceType.corner], 7);
      expect(used[CircuitPieceType.straight], 2);
      expect(
        used[CircuitPieceType.corner],
        puzzle.inventory[CircuitPieceType.corner],
      );
      expect(
        used[CircuitPieceType.straight],
        puzzle.inventory[CircuitPieceType.straight],
      );
    });

    test('empty placement is disconnected and powers only the source', () {
      final evaluation = _realPuzzle().evaluate(
        const <CircuitCoordinate, PlacedPiece>{},
      );

      expect(evaluation.isConnected, isFalse);
      expect(evaluation.isSolved, isFalse);
      expect(evaluation.actualSignal, 2);
      expect(evaluation.poweredCells, <CircuitCoordinate>{(1, 0)});
    });
  });
}
