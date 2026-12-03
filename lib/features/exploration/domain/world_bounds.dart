import 'world_point.dart';

/// Immutable, validated rectangle of playable world space.
///
/// Coordinates are world units with positive Y pointing down. Validation runs
/// on construction, so an instance always describes a finite, positive area.
final class WorldBounds {
  WorldBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  }) {
    if (!left.isFinite ||
        !top.isFinite ||
        !right.isFinite ||
        !bottom.isFinite) {
      throw ArgumentError('World bounds must be finite.');
    }
    if (right <= left) {
      throw ArgumentError.value(
        right,
        'right',
        'must be greater than left ($left)',
      );
    }
    if (bottom <= top) {
      throw ArgumentError.value(
        bottom,
        'bottom',
        'must be greater than top ($top)',
      );
    }
  }

  /// Creates bounds of [width] x [height] centered on the world origin.
  factory WorldBounds.centered({
    required double width,
    required double height,
  }) {
    if (!width.isFinite || width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive and finite');
    }
    if (!height.isFinite || height <= 0) {
      throw ArgumentError.value(
        height,
        'height',
        'must be positive and finite',
      );
    }
    return WorldBounds(
      left: -width / 2,
      top: -height / 2,
      right: width / 2,
      bottom: height / 2,
    );
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  WorldPoint get center =>
      WorldPoint(x: (left + right) / 2, y: (top + bottom) / 2);

  /// Whether [point] lies inside or on the edge of these bounds.
  bool contains(WorldPoint point) =>
      point.x >= left &&
      point.x <= right &&
      point.y >= top &&
      point.y <= bottom;

  @override
  bool operator ==(Object other) =>
      other is WorldBounds &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() =>
      'WorldBounds(left: $left, top: $top, right: $right, bottom: $bottom)';
}
