import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/commands/movement_gate.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/circuit_evaluation.dart';
import '../domain/circuit_piece_type.dart';
import '../domain/navigation_station_sequence.dart';
import '../domain/placed_piece.dart';
import '../domain/puzzle_definition.dart';

/// Immutable snapshot of the active grid circuit puzzle and player progress.
///
/// [placedPieces] maps grid coordinates to placed pieces, the remaining
/// inventory is derived from the definition minus placed pieces, and
/// [evaluation] is the live circuit trace updated after every edit.
final class PuzzleState {
  PuzzleState({
    this.activePuzzle,
    this.selectedPieceType,
    Map<CircuitCoordinate, PlacedPiece> placedPieces =
        const <CircuitCoordinate, PlacedPiece>{},
    this.selectedCell,
    Iterable<String> solvedPuzzleIds = const <String>[],
    this.evaluation,
    this.submitAttempted = false,
    this.isOpen = false,
    this.errorMessage,
  }) : placedPieces = Map<CircuitCoordinate, PlacedPiece>.unmodifiable(
         placedPieces,
       ),
       solvedPuzzleIds = Set<String>.unmodifiable(solvedPuzzleIds);

  /// The puzzle currently shown, or `null` when closed.
  final PuzzleDefinition? activePuzzle;

  /// Piece type selected for placement into empty cells.
  final CircuitPieceType? selectedPieceType;

  /// Pieces placed on empty cells, keyed by `(row, col)`. Unmodifiable.
  final Map<CircuitCoordinate, PlacedPiece> placedPieces;

  /// Last tapped or selected cell, used by ROTATE and REMOVE actions.
  final CircuitCoordinate? selectedCell;

  /// Ids of puzzles solved this session. Unmodifiable.
  final Set<String> solvedPuzzleIds;

  /// Live circuit evaluation for the current placement, or `null` when closed.
  final CircuitEvaluation? evaluation;

  /// Whether the player has pressed TEST CIRCUIT since the last edit.
  final bool submitAttempted;

  /// Whether the puzzle overlay is open.
  final bool isOpen;

  /// Content load or lookup failure shown by the overlay, if any.
  final String? errorMessage;

  /// Remaining piece counts: definition inventory minus placed pieces.
  Map<CircuitPieceType, int> get remainingInventory {
    final puzzle = activePuzzle;
    if (puzzle == null) {
      return const <CircuitPieceType, int>{};
    }
    final used = <CircuitPieceType, int>{};
    for (final piece in placedPieces.values) {
      used[piece.type] = (used[piece.type] ?? 0) + 1;
    }
    return Map<CircuitPieceType, int>.unmodifiable(<CircuitPieceType, int>{
      for (final entry in puzzle.inventory.entries)
        entry.key: entry.value - (used[entry.key] ?? 0),
    });
  }

  /// Remaining stock of [type], or `0` when the puzzle does not author it.
  int remainingCount(CircuitPieceType type) => remainingInventory[type] ?? 0;

  /// Placed piece at [selectedCell], or `null` when none is selected.
  PlacedPiece? get selectedPiece {
    final cell = selectedCell;
    if (cell == null) {
      return null;
    }
    return placedPieces[cell];
  }

  /// Whether the active puzzle id is marked solved this session.
  bool get isCurrentPuzzleSolved {
    final puzzle = activePuzzle;
    return puzzle != null && solvedPuzzleIds.contains(puzzle.id);
  }

  /// One-based stage of the active station circuit, or null for other puzzles.
  int? get navigationStationStage {
    final index = navigationStationPuzzleIds.indexWhere(
      (id) => id == activePuzzle?.id,
    );
    return index < 0 ? null : index + 1;
  }

  bool get navigationStationAllSolved =>
      isNavigationStationRepaired(solvedPuzzleIds);

  bool get canAdvanceNavigationStation =>
      isOpen &&
      navigationStationStage != null &&
      isCurrentPuzzleSolved &&
      !navigationStationAllSolved;

  PuzzleState copyWith({
    PuzzleDefinition? activePuzzle,
    bool clearActivePuzzle = false,
    CircuitPieceType? selectedPieceType,
    bool clearSelectedPieceType = false,
    Map<CircuitCoordinate, PlacedPiece>? placedPieces,
    CircuitCoordinate? selectedCell,
    bool clearSelectedCell = false,
    Set<String>? solvedPuzzleIds,
    CircuitEvaluation? evaluation,
    bool clearEvaluation = false,
    bool? submitAttempted,
    bool? isOpen,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return PuzzleState(
      activePuzzle: clearActivePuzzle
          ? null
          : (activePuzzle ?? this.activePuzzle),
      selectedPieceType: clearSelectedPieceType
          ? null
          : (selectedPieceType ?? this.selectedPieceType),
      placedPieces: placedPieces ?? this.placedPieces,
      selectedCell: clearSelectedCell
          ? null
          : (selectedCell ?? this.selectedCell),
      solvedPuzzleIds: solvedPuzzleIds ?? this.solvedPuzzleIds,
      evaluation: clearEvaluation ? null : (evaluation ?? this.evaluation),
      submitAttempted: submitAttempted ?? this.submitAttempted,
      isOpen: isOpen ?? this.isOpen,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Loads puzzle content and owns the active grid circuit session.
///
/// Movement is paused only after the puzzle loads successfully, then resumed
/// when the puzzle closes. The pause is held through [MovementGate], so another
/// open overlay keeps movement paused even if the puzzle closes first.
final class PuzzleController extends Notifier<PuzzleState> {
  int _openRequestId = 0;

  MovementGate get _gate => ref.read(movementGateProvider);

  @override
  PuzzleState build() => PuzzleState();

  /// Opens the first unfinished circuit, or the completed core for inspection.
  Future<void> openNavigationStation() => open(
    navigationStationPuzzleIds.firstWhere(
      (id) => !state.solvedPuzzleIds.contains(id),
      orElse: () => navigationStationPuzzleIds.last,
    ),
  );

  Future<void> openNextNavigationPuzzle() async {
    if (state.canAdvanceNavigationStation) {
      await openNavigationStation();
    }
  }

  /// Loads [puzzleId], pauses player movement and opens the puzzle.
  ///
  /// A failed load or an unknown id leaves movement enabled and exposes
  /// [PuzzleState.errorMessage].
  Future<void> open(String puzzleId) async {
    final requestId = ++_openRequestId;
    // Keep the existing overlay and its movement pause during a stage swap.
    final List<PuzzleDefinition> definitions;
    try {
      definitions = await ref.read(puzzleDefinitionsProvider.future);
    } catch (error) {
      if (requestId != _openRequestId) {
        return;
      }
      _failOpen(
        error is AppFailure ? error.message : 'Puzzle content failed to load.',
      );
      return;
    }
    if (requestId != _openRequestId) {
      return;
    }

    PuzzleDefinition? puzzle;
    for (final candidate in definitions) {
      if (candidate.id == puzzleId) {
        puzzle = candidate;
        break;
      }
    }
    if (puzzle == null) {
      _failOpen('Unknown puzzle "$puzzleId".');
      return;
    }

    _gate.pause(this);
    state = PuzzleState(
      activePuzzle: puzzle,
      selectedPieceType: _firstAvailableType(puzzle),
      placedPieces: const <CircuitCoordinate, PlacedPiece>{},
      solvedPuzzleIds: state.solvedPuzzleIds,
      evaluation: puzzle.evaluate(const <CircuitCoordinate, PlacedPiece>{}),
      isOpen: true,
    );
  }

  void _failOpen(String message) {
    if (state.isOpen) {
      _gate.resume(this);
    }
    state = PuzzleState(
      solvedPuzzleIds: state.solvedPuzzleIds,
      errorMessage: message,
    );
  }

  /// Selects [type] for placement into empty cells.
  ///
  /// Types outside the puzzle inventory or out of stock are ignored.
  void selectPieceType(CircuitPieceType type) {
    final puzzle = state.activePuzzle;
    if (!state.isOpen || puzzle == null) {
      return;
    }
    if (!puzzle.inventory.containsKey(type) ||
        state.remainingCount(type) <= 0) {
      return;
    }
    state = state.copyWith(selectedPieceType: type);
  }

  /// Handles a tap on cell ([row], [col]).
  ///
  /// An empty cell receives the selected piece when one is in stock. A cell
  /// that already holds a placed piece rotates it 90 degrees clockwise. Fixed,
  /// locked and out-of-bounds cells are ignored.
  void tapCell(int row, int col) {
    final puzzle = state.activePuzzle;
    if (!state.isOpen || puzzle == null) {
      return;
    }
    if (row < 0 || row >= puzzle.rows || col < 0 || col >= puzzle.cols) {
      return;
    }
    final cell = puzzle.cellAt(row, col);
    if (cell != null && !cell.isEmpty) {
      return;
    }
    final coordinate = (row, col);
    final existing = state.placedPieces[coordinate];
    if (existing != null) {
      _updatePieces(<CircuitCoordinate, PlacedPiece>{
        ...state.placedPieces,
        coordinate: existing.rotatedClockwise(),
      }, selectedCell: coordinate);
      return;
    }
    final type = state.selectedPieceType;
    if (type == null || state.remainingCount(type) <= 0) {
      return;
    }
    _updatePieces(<CircuitCoordinate, PlacedPiece>{
      ...state.placedPieces,
      coordinate: PlacedPiece(type: type, rotationQuarterTurns: 0),
    }, selectedCell: coordinate);
  }

  /// Rotates the placed piece at [state.selectedCell], if any.
  void rotateSelected() {
    final puzzle = state.activePuzzle;
    final cell = state.selectedCell;
    if (!state.isOpen || puzzle == null || cell == null) {
      return;
    }
    final existing = state.placedPieces[cell];
    if (existing == null) {
      return;
    }
    _updatePieces(<CircuitCoordinate, PlacedPiece>{
      ...state.placedPieces,
      cell: existing.rotatedClockwise(),
    }, selectedCell: cell);
  }

  /// Removes the placed piece on cell ([row], [col]), if any.
  void removePiece(int row, int col) {
    final puzzle = state.activePuzzle;
    if (!state.isOpen || puzzle == null) {
      return;
    }
    final coordinate = (row, col);
    if (!state.placedPieces.containsKey(coordinate)) {
      return;
    }
    final next = Map<CircuitCoordinate, PlacedPiece>.of(state.placedPieces)
      ..remove(coordinate);
    _updatePieces(next, clearSelectedCell: state.selectedCell == coordinate);
  }

  /// Removes the placed piece at [state.selectedCell], if any.
  void removeSelected() {
    final cell = state.selectedCell;
    if (cell == null) {
      return;
    }
    removePiece(cell.$1, cell.$2);
  }

  /// Clears placed pieces and restores stock, selection and feedback.
  void resetInputs() {
    final puzzle = state.activePuzzle;
    if (!state.isOpen || puzzle == null) {
      return;
    }
    const empty = <CircuitCoordinate, PlacedPiece>{};
    state = state.copyWith(
      placedPieces: empty,
      selectedPieceType: _firstAvailableType(puzzle),
      clearSelectedCell: true,
      evaluation: puzzle.evaluate(empty),
      submitAttempted: false,
      clearErrorMessage: true,
    );
  }

  /// Checks the live evaluation and marks the puzzle solved on success.
  void submit() {
    final puzzle = state.activePuzzle;
    if (!state.isOpen || puzzle == null) {
      return;
    }
    final evaluation = state.evaluation ?? puzzle.evaluate(state.placedPieces);
    final solved = <String>{...state.solvedPuzzleIds};
    if (evaluation.isSolved) {
      solved.add(puzzle.id);
    }
    state = state.copyWith(
      evaluation: evaluation,
      solvedPuzzleIds: solved,
      submitAttempted: true,
      clearErrorMessage: true,
    );
  }

  /// Closes the active puzzle and resumes movement if it was paused.
  void close() {
    _openRequestId++;
    if (state.isOpen) {
      _gate.resume(this);
    }
    state = PuzzleState(solvedPuzzleIds: state.solvedPuzzleIds);
  }

  /// Replaces the solved puzzle ids, used when restoring a save.
  void replaceSolvedIds(Set<String> puzzleIds) {
    state = state.copyWith(
      solvedPuzzleIds: puzzleIds
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toSet(),
    );
  }

  /// Clears the whole puzzle session and resumes movement if paused.
  void resetAll() {
    _openRequestId++;
    if (state.isOpen) {
      _gate.resume(this);
    }
    state = PuzzleState();
  }

  void _updatePieces(
    Map<CircuitCoordinate, PlacedPiece> pieces, {
    CircuitCoordinate? selectedCell,
    bool clearSelectedCell = false,
  }) {
    final puzzle = state.activePuzzle!;
    state = state.copyWith(
      placedPieces: pieces,
      selectedCell: selectedCell,
      clearSelectedCell: clearSelectedCell,
      evaluation: puzzle.evaluate(pieces),
      submitAttempted: false,
      clearErrorMessage: true,
    );
  }

  CircuitPieceType? _firstAvailableType(PuzzleDefinition puzzle) {
    for (final type in CircuitPieceType.values) {
      if ((puzzle.inventory[type] ?? 0) > 0) {
        return type;
      }
    }
    return null;
  }
}
