import 'direction.dart';

/// Placeable cable piece kinds carried in the puzzle inventory.
///
/// Each type is defined by its base open sides at rotation `0`; a placed piece
/// rotates those sides clockwise in 90-degree steps.
enum CircuitPieceType {
  straight('straight', <Direction>{Direction.north, Direction.south}),
  corner('corner', <Direction>{Direction.north, Direction.east}),
  tJunction('tJunction', <Direction>{
    Direction.north,
    Direction.east,
    Direction.west,
  }),
  cross('cross', <Direction>{
    Direction.north,
    Direction.east,
    Direction.south,
    Direction.west,
  });

  const CircuitPieceType(this.jsonName, this._baseSides);

  /// Stable name used in authored puzzle JSON.
  final String jsonName;

  final Set<Direction> _baseSides;

  /// Open sides at rotation `0`. Unmodifiable.
  Set<Direction> get baseSides => Set<Direction>.unmodifiable(_baseSides);

  /// Open sides after [rotationQuarterTurns] clockwise quarter turns.
  ///
  /// Throws [ArgumentError] when the rotation is outside `0..3`.
  Set<Direction> sidesAt(int rotationQuarterTurns) {
    if (rotationQuarterTurns < 0 || rotationQuarterTurns > 3) {
      throw ArgumentError.value(
        rotationQuarterTurns,
        'rotationQuarterTurns',
        'must be between 0 and 3',
      );
    }
    return rotateSides(_baseSides, rotationQuarterTurns);
  }

  /// Returns the piece type with JSON name [name], or `null` when unknown.
  static CircuitPieceType? fromJsonName(String name) {
    for (final type in CircuitPieceType.values) {
      if (type.jsonName == name) {
        return type;
      }
    }
    return null;
  }
}
