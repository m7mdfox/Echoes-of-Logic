/// Grid coordinate `(row, col)` used as a placed-piece map key.
typedef CircuitCoordinate = (int row, int col);

/// Result of tracing the live circuit from the source cell.
final class CircuitEvaluation {
  CircuitEvaluation({
    required this.isConnected,
    required this.actualSignal,
    required this.targetSignal,
    required Iterable<CircuitCoordinate> poweredCells,
    required this.reachedTarget,
  }) : poweredCells = Set<CircuitCoordinate>.unmodifiable(poweredCells);

  /// Whether the source reaches the target through open touching sides.
  final bool isConnected;

  /// Signal at the target: source base signal plus traversed modifier deltas.
  final int actualSignal;

  /// Signal the target requires.
  final int targetSignal;

  /// Cells energised by the source: the glowing circuit path. Unmodifiable.
  final Set<CircuitCoordinate> poweredCells;

  /// Whether the target cell is reachable from the source.
  final bool reachedTarget;

  /// Whether the circuit is connected and the signal matches the target.
  bool get isSolved => isConnected && actualSignal == targetSignal;

  /// Whether the cell at ([row], [col]) is part of the energised path.
  bool isCellPowered(int row, int col) => poweredCells.contains((row, col));

  @override
  bool operator ==(Object other) =>
      other is CircuitEvaluation &&
      other.isConnected == isConnected &&
      other.reachedTarget == reachedTarget &&
      other.actualSignal == actualSignal &&
      other.targetSignal == targetSignal &&
      other.poweredCells.length == poweredCells.length &&
      other.poweredCells.containsAll(poweredCells);

  @override
  int get hashCode => Object.hash(
    isConnected,
    reachedTarget,
    actualSignal,
    targetSignal,
    Object.hashAllUnordered(poweredCells),
  );

  @override
  String toString() =>
      'CircuitEvaluation(connected=$isConnected, signal=$actualSignal/'
      '$targetSignal, powered=${poweredCells.length})';
}
