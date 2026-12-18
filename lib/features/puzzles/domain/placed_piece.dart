import 'circuit_piece_type.dart';
import 'direction.dart';

/// One player-placed cable piece on the board.
final class PlacedPiece {
  PlacedPiece({required this.type, required this.rotationQuarterTurns}) {
    if (rotationQuarterTurns < 0 || rotationQuarterTurns > 3) {
      throw ArgumentError.value(
        rotationQuarterTurns,
        'rotationQuarterTurns',
        'must be between 0 and 3',
      );
    }
  }

  /// Kind of cable piece placed here.
  final CircuitPieceType type;

  /// Clockwise rotation in quarter turns, `0..3`.
  final int rotationQuarterTurns;

  /// Open connector sides for the current rotation.
  Set<Direction> get openSides => type.sidesAt(rotationQuarterTurns);

  /// The same piece rotated one quarter turn clockwise.
  PlacedPiece rotatedClockwise() => PlacedPiece(
    type: type,
    rotationQuarterTurns: (rotationQuarterTurns + 1) % 4,
  );

  @override
  bool operator ==(Object other) =>
      other is PlacedPiece &&
      other.type == type &&
      other.rotationQuarterTurns == rotationQuarterTurns;

  @override
  int get hashCode => Object.hash(type, rotationQuarterTurns);

  @override
  String toString() => 'PlacedPiece(${type.jsonName}, $rotationQuarterTurns)';
}
