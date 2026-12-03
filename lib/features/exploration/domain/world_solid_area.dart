/// Immutable, validated axis-aligned solid area in world units.
///
/// Solid areas are plain collision geometry: no rendering, identity or
/// behaviour. They are deliberately independent of the engine so authored map
/// data can later produce them without depending on Flame or `dart:ui`.
final class WorldSolidArea {
  WorldSolidArea({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  }) {
    if (!left.isFinite ||
        !top.isFinite ||
        !width.isFinite ||
        !height.isFinite) {
      throw ArgumentError(
        'Solid area coordinates and dimensions must be finite.',
      );
    }
    if (width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
    if (height <= 0) {
      throw ArgumentError.value(height, 'height', 'must be positive');
    }
  }

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;

  /// Value equality, used to detect exact duplicates in a definition.
  @override
  bool operator ==(Object other) =>
      other is WorldSolidArea &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'WorldSolidArea($left, $top, $width x $height)';
}
