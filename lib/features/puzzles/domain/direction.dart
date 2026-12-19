/// Cardinal directions used by circuit tiles and grid neighbours.
///
/// Pure Dart: no Flutter, Flame, Drift or HTTP imports. Clockwise order is
/// north, east, south, west.
enum Direction {
  north('north', -1, 0),
  east('east', 0, 1),
  south('south', 1, 0),
  west('west', 0, -1);

  const Direction(this.jsonName, this.rowDelta, this.colDelta);

  /// Stable name used in authored puzzle JSON.
  final String jsonName;

  /// Row offset of the neighbouring cell in this direction.
  final int rowDelta;

  /// Column offset of the neighbouring cell in this direction.
  final int colDelta;

  /// The opposite side, used to match two touching connector edges.
  Direction get opposite => switch (this) {
    Direction.north => Direction.south,
    Direction.east => Direction.west,
    Direction.south => Direction.north,
    Direction.west => Direction.east,
  };

  /// The direction 90 degrees clockwise from this one.
  Direction get clockwise => switch (this) {
    Direction.north => Direction.east,
    Direction.east => Direction.south,
    Direction.south => Direction.west,
    Direction.west => Direction.north,
  };

  /// Rotates this direction by [quarterTurns] 90-degree clockwise steps.
  Direction rotatedClockwise(int quarterTurns) {
    var result = this;
    final steps = quarterTurns % 4;
    for (var step = 0; step < steps; step++) {
      result = result.clockwise;
    }
    return result;
  }

  /// Returns the direction with JSON name [name], or `null` when unknown.
  static Direction? fromJsonName(String name) {
    for (final direction in Direction.values) {
      if (direction.jsonName == name) {
        return direction;
      }
    }
    return null;
  }
}

/// Rotates a connector [sides] set by [quarterTurns] 90-degree clockwise steps.
///
/// Quarter turns wrap modulo four, so `0` and `4` return the same sides.
Set<Direction> rotateSides(Iterable<Direction> sides, int quarterTurns) {
  final steps = quarterTurns % 4;
  return Set<Direction>.unmodifiable(<Direction>{
    for (final side in sides) side.rotatedClockwise(steps),
  });
}
