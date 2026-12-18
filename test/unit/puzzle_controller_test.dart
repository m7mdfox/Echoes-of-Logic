import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_cell.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/direction.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePuzzleRepository implements PuzzleRepository {
  _FakePuzzleRepository(this.puzzles);

  final List<PuzzleDefinition> puzzles;

  @override
  Future<List<PuzzleDefinition>> loadPuzzles() async => puzzles;
}

class _ThrowingPuzzleRepository implements PuzzleRepository {
  _ThrowingPuzzleRepository(this.error);

  final Object error;

  @override
  Future<List<PuzzleDefinition>> loadPuzzles() async => throw error;
}

PuzzleDefinition _linePuzzle({
  String id = 'test_puzzle',
  Map<CircuitPieceType, int>? inventory,
}) => PuzzleDefinition(
  id: id,
  title: 'Test Puzzle',
  description: 'Repair the relay network',
  rows: 1,
  cols: 3,
  inventory:
      inventory ?? const <CircuitPieceType, int>{CircuitPieceType.straight: 1},
  cells: <CircuitCell>[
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
  ],
);

PuzzleDefinition _stockPuzzle() => PuzzleDefinition(
  id: 'stock_puzzle',
  title: 'Stock Puzzle',
  description: 'Limited stock',
  rows: 1,
  cols: 4,
  inventory: const <CircuitPieceType, int>{CircuitPieceType.straight: 1},
  cells: <CircuitCell>[
    CircuitCell.source(
      row: 0,
      col: 0,
      exits: const <Direction>[Direction.east],
      baseSignal: 2,
    ),
    CircuitCell.target(
      row: 0,
      col: 3,
      entries: const <Direction>[Direction.west],
      targetSignal: 2,
    ),
  ],
);

void main() {
  ProviderContainer createContainer({
    List<PuzzleDefinition>? puzzles,
    Object? loadError,
  }) {
    final container = ProviderContainer(
      overrides: [
        puzzleRepositoryProvider.overrideWithValue(
          loadError == null
              ? _FakePuzzleRepository(
                  puzzles ?? <PuzzleDefinition>[_linePuzzle()],
                )
              : _ThrowingPuzzleRepository(loadError),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'open loads the grid puzzle, pauses movement and evaluates live',
    () async {
      final container = createContainer();
      final controller = container.read(puzzleControllerProvider.notifier);

      await controller.open('test_puzzle');

      final state = container.read(puzzleControllerProvider);
      expect(state.isOpen, isTrue);
      expect(state.activePuzzle?.id, 'test_puzzle');
      expect(state.selectedPieceType, CircuitPieceType.straight);
      expect(state.placedPieces, isEmpty);
      expect(state.remainingCount(CircuitPieceType.straight), 1);
      expect(state.evaluation?.isConnected, isFalse);
      expect(state.evaluation?.actualSignal, 2);
      expect(state.evaluation?.targetSignal, 2);
      expect(container.read(movementGateProvider).isPaused, isTrue);
    },
  );

  test('unknown puzzle id reports an error and stays closed', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);

    await controller.open('missing');

    final state = container.read(puzzleControllerProvider);
    expect(state.isOpen, isFalse);
    expect(state.activePuzzle, isNull);
    expect(state.errorMessage, contains('missing'));
    expect(container.read(movementGateProvider).isPaused, isFalse);
  });

  test(
    'station progresses in order and reopens at the first unsolved stage',
    () async {
      final container = createContainer(
        puzzles: [
          for (final id in navigationStationPuzzleIds) _linePuzzle(id: id),
        ],
      );
      final controller = container.read(puzzleControllerProvider.notifier);
      final gate = container.read(movementGateProvider);
      await controller.openNavigationStation();
      await controller.openNextNavigationPuzzle();
      expect(
        container.read(puzzleControllerProvider).navigationStationStage,
        1,
      );

      for (var stage = 1; stage <= navigationStationPuzzleIds.length; stage++) {
        final before = container.read(puzzleControllerProvider);
        expect(before.navigationStationStage, stage);
        expect(before.placedPieces, isEmpty);
        expect(before.isOpen, isTrue);
        expect(gate.isPaused, isTrue);
        controller.tapCell(0, 1);
        controller.rotateSelected();
        controller.submit();

        final after = container.read(puzzleControllerProvider);
        final allSolved = stage == navigationStationPuzzleIds.length;
        expect(
          after.solvedPuzzleIds,
          navigationStationPuzzleIds.take(stage).toSet(),
        );
        expect(after.navigationStationAllSolved, allSolved);
        expect(after.canAdvanceNavigationStation, !allSolved);
        if (stage == 1) {
          controller.close();
          await controller.openNavigationStation();
        } else {
          await controller.openNextNavigationPuzzle();
        }
      }

      controller.close();
      await controller.openNavigationStation();
      final repaired = container.read(puzzleControllerProvider);
      expect(repaired.activePuzzle?.id, navigationStationPuzzleIds.last);
      expect(repaired.navigationStationAllSolved, isTrue);
    },
  );

  test('failed content load reports an error and stays closed', () async {
    final container = createContainer(loadError: StateError('no asset'));
    final controller = container.read(puzzleControllerProvider.notifier);

    await controller.open('test_puzzle');

    final state = container.read(puzzleControllerProvider);
    expect(state.isOpen, isFalse);
    expect(state.errorMessage, isNotNull);
    expect(container.read(movementGateProvider).isPaused, isFalse);
  });

  test('selectPieceType ignores pieces outside the inventory', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');

    controller.selectPieceType(CircuitPieceType.corner);
    expect(
      container.read(puzzleControllerProvider).selectedPieceType,
      CircuitPieceType.straight,
    );
  });

  test('tapCell places, rotates and ignores fixed cells', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');

    controller.tapCell(0, 0);
    expect(container.read(puzzleControllerProvider).placedPieces, isEmpty);

    controller.tapCell(0, 1);
    var state = container.read(puzzleControllerProvider);
    expect(
      state.placedPieces[(0, 1)],
      PlacedPiece(type: CircuitPieceType.straight, rotationQuarterTurns: 0),
    );
    expect(state.remainingCount(CircuitPieceType.straight), 0);
    expect(state.selectedCell, (0, 1));
    expect(state.evaluation?.isConnected, isFalse);

    controller.tapCell(0, 1);
    state = container.read(puzzleControllerProvider);
    expect(state.placedPieces[(0, 1)]?.rotationQuarterTurns, 1);
    expect(state.evaluation?.isConnected, isTrue);
    expect(state.evaluation?.isSolved, isTrue);
  });

  test('inventory limits prevent placing more pieces than authored', () async {
    final container = createContainer(
      puzzles: <PuzzleDefinition>[_stockPuzzle()],
    );
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('stock_puzzle');

    controller.tapCell(0, 1);
    expect(
      container
          .read(puzzleControllerProvider)
          .remainingCount(CircuitPieceType.straight),
      0,
    );

    controller.tapCell(0, 2);
    final state = container.read(puzzleControllerProvider);
    expect(state.placedPieces.keys, <(int, int)>[(0, 1)]);
  });

  test('removePiece and rotateSelected edit the placed piece', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);

    controller.rotateSelected();
    expect(
      container
          .read(puzzleControllerProvider)
          .placedPieces[(0, 1)]
          ?.rotationQuarterTurns,
      1,
    );

    controller.removePiece(0, 1);
    final state = container.read(puzzleControllerProvider);
    expect(state.placedPieces, isEmpty);
    expect(state.selectedCell, isNull);
    expect(state.remainingCount(CircuitPieceType.straight), 1);
    expect(state.evaluation?.isConnected, isFalse);
  });

  test('removeSelected clears the selected placed piece', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);

    controller.removeSelected();

    expect(container.read(puzzleControllerProvider).placedPieces, isEmpty);
  });

  test('failed submit keeps the puzzle unsolved', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);

    controller.submit();

    final state = container.read(puzzleControllerProvider);
    expect(state.submitAttempted, isTrue);
    expect(state.evaluation?.isSolved, isFalse);
    expect(state.solvedPuzzleIds, isEmpty);
  });

  test('solved submit marks the puzzle solved', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);
    controller.tapCell(0, 1);

    controller.submit();

    final state = container.read(puzzleControllerProvider);
    expect(state.evaluation?.isSolved, isTrue);
    expect(state.submitAttempted, isTrue);
    expect(state.solvedPuzzleIds, <String>{'test_puzzle'});
    expect(state.isCurrentPuzzleSolved, isTrue);
  });

  test('resetInputs clears pieces, stock and feedback', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);
    controller.tapCell(0, 1);
    controller.submit();

    controller.resetInputs();

    final state = container.read(puzzleControllerProvider);
    expect(state.placedPieces, isEmpty);
    expect(state.selectedCell, isNull);
    expect(state.submitAttempted, isFalse);
    expect(state.remainingCount(CircuitPieceType.straight), 1);
    expect(state.evaluation?.isConnected, isFalse);
    expect(state.isOpen, isTrue);
  });

  test('close resumes movement and keeps solved ids', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');
    controller.tapCell(0, 1);
    controller.tapCell(0, 1);
    controller.submit();

    controller.close();

    final state = container.read(puzzleControllerProvider);
    expect(state.isOpen, isFalse);
    expect(state.activePuzzle, isNull);
    expect(state.evaluation, isNull);
    expect(state.solvedPuzzleIds, <String>{'test_puzzle'});
    expect(container.read(movementGateProvider).isPaused, isFalse);
  });

  test('replaceSolvedIds and resetAll manage the solved set', () async {
    final container = createContainer();
    final controller = container.read(puzzleControllerProvider.notifier);
    await controller.open('test_puzzle');

    controller.replaceSolvedIds(<String>{'test_puzzle', '  '});
    expect(container.read(puzzleControllerProvider).solvedPuzzleIds, <String>{
      'test_puzzle',
    });

    controller.resetAll();
    final state = container.read(puzzleControllerProvider);
    expect(state.isOpen, isFalse);
    expect(state.solvedPuzzleIds, isEmpty);
    expect(container.read(movementGateProvider).isPaused, isFalse);
  });
}
