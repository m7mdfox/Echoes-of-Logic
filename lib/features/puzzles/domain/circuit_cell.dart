import 'direction.dart';

/// Kinds of cell that can appear in a grid circuit puzzle.
enum CircuitTileKind { empty, obstacle, source, target, fixedPiece }

/// Immutable, validated cell of a grid circuit puzzle.
///
/// Fixed kinds ([source], [target], [fixedPiece], [obstacle]) carry their own
/// sides and signal values. [empty] cells are walkable slots where the player
/// may place an inventory piece.
final class CircuitCell {
  CircuitCell._({
    required this.row,
    required this.col,
    required this.kind,
    required Iterable<Direction> sides,
    this.baseSignal,
    this.targetSignal,
    this.signalDelta,
  }) : sides = Set<Direction>.unmodifiable(sides) {
    if (row < 0) {
      throw ArgumentError.value(row, 'row', 'must not be negative');
    }
    if (col < 0) {
      throw ArgumentError.value(col, 'col', 'must not be negative');
    }
  }

  /// Walkable slot where the player may place a piece.
  CircuitCell.empty({required int row, required int col})
    : this._(row: row, col: col, kind: CircuitTileKind.empty, sides: const []);

  /// Locked cell the player cannot use or route through.
  CircuitCell.obstacle({required int row, required int col})
    : this._(
        row: row,
        col: col,
        kind: CircuitTileKind.obstacle,
        sides: const [],
      );

  /// Fixed signal source with authored exit [exits] and [baseSignal].
  CircuitCell.source({
    required int row,
    required int col,
    required Iterable<Direction> exits,
    required int baseSignal,
  }) : this._(
         row: row,
         col: col,
         kind: CircuitTileKind.source,
         sides: _validatedSides(exits, 'exits'),
         baseSignal: _validatedSignal(baseSignal, 'baseSignal'),
       );

  /// Fixed signal target with authored entry [entries] and [targetSignal].
  CircuitCell.target({
    required int row,
    required int col,
    required Iterable<Direction> entries,
    required int targetSignal,
  }) : this._(
         row: row,
         col: col,
         kind: CircuitTileKind.target,
         sides: _validatedSides(entries, 'entries'),
         targetSignal: _validatedSignal(targetSignal, 'targetSignal'),
       );

  /// Pre-placed cable/node with optional [signalDelta].
  ///
  /// Positive deltas boost the signal; negative deltas drain it.
  CircuitCell.fixedPiece({
    required int row,
    required int col,
    required Iterable<Direction> sides,
    int signalDelta = 0,
  }) : this._(
         row: row,
         col: col,
         kind: CircuitTileKind.fixedPiece,
         sides: _validatedSides(sides, 'sides'),
         signalDelta: signalDelta,
       );

  static int _validatedSignal(int value, String name) {
    if (value < 0) {
      throw ArgumentError.value(value, name, 'must not be negative');
    }
    return value;
  }

  static List<Direction> _validatedSides(
    Iterable<Direction> sides,
    String name,
  ) {
    final list = List<Direction>.of(sides);
    if (list.isEmpty) {
      throw ArgumentError.value(sides, name, 'must not be empty');
    }
    if (list.toSet().length != list.length) {
      throw ArgumentError.value(sides, name, 'must not contain duplicates');
    }
    return list;
  }

  /// Row index on the grid.
  final int row;

  /// Column index on the grid.
  final int col;

  /// Kind of tile this cell represents.
  final CircuitTileKind kind;

  /// Authored open sides for fixed cells; empty for empty/obstacle cells.
  final Set<Direction> sides;

  /// Source signal for a source cell, otherwise `null`.
  final int? baseSignal;

  /// Required signal for a target cell, otherwise `null`.
  final int? targetSignal;

  /// Signal change for a fixed modifier cell, otherwise `null`.
  final int? signalDelta;

  bool get isEmpty => kind == CircuitTileKind.empty;
  bool get isObstacle => kind == CircuitTileKind.obstacle;
  bool get isSource => kind == CircuitTileKind.source;
  bool get isTarget => kind == CircuitTileKind.target;
  bool get isFixedPiece => kind == CircuitTileKind.fixedPiece;

  @override
  bool operator ==(Object other) =>
      other is CircuitCell &&
      other.row == row &&
      other.col == col &&
      other.kind == kind &&
      other.baseSignal == baseSignal &&
      other.targetSignal == targetSignal &&
      other.signalDelta == signalDelta &&
      other.sides.length == sides.length &&
      other.sides.containsAll(sides);

  @override
  int get hashCode => Object.hash(
    row,
    col,
    kind,
    baseSignal,
    targetSignal,
    signalDelta,
    sides.length,
  );

  @override
  String toString() => 'CircuitCell($row,$col,${kind.name})';
}
