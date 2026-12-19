import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';

/// Placement and clockwise rotation for each authored station circuit.
const navigationStationSolutions = <List<(CircuitPieceType, int, int, int)>>[
  [
    (CircuitPieceType.corner, 1, 1, 2),
    (CircuitPieceType.corner, 2, 1, 0),
    (CircuitPieceType.corner, 2, 3, 3),
    (CircuitPieceType.corner, 0, 3, 1),
    (CircuitPieceType.corner, 0, 5, 2),
    (CircuitPieceType.corner, 2, 5, 0),
    (CircuitPieceType.corner, 2, 6, 3),
    (CircuitPieceType.straight, 2, 2, 1),
    (CircuitPieceType.straight, 0, 4, 1),
  ],
  [
    (CircuitPieceType.straight, 2, 1, 1),
    (CircuitPieceType.tJunction, 2, 2, 0),
    (CircuitPieceType.corner, 0, 2, 1),
    (CircuitPieceType.straight, 0, 3, 1),
    (CircuitPieceType.corner, 0, 4, 2),
    (CircuitPieceType.corner, 2, 4, 0),
    (CircuitPieceType.straight, 2, 5, 1),
    (CircuitPieceType.corner, 2, 6, 2),
    (CircuitPieceType.corner, 3, 6, 0),
  ],
  [
    (CircuitPieceType.corner, 4, 1, 3),
    (CircuitPieceType.corner, 2, 1, 1),
    (CircuitPieceType.straight, 2, 2, 1),
    (CircuitPieceType.cross, 2, 3, 0),
    (CircuitPieceType.corner, 0, 3, 1),
    (CircuitPieceType.straight, 0, 4, 1),
    (CircuitPieceType.corner, 0, 5, 2),
    (CircuitPieceType.corner, 2, 5, 0),
    (CircuitPieceType.straight, 2, 6, 1),
    (CircuitPieceType.corner, 2, 7, 2),
  ],
];
