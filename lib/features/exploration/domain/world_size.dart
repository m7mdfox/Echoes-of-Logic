/// Engine-independent width/height pair in world units.
///
/// Used for authored contact footprints such as overworld enemies, which are
/// not collision geometry and therefore are not [WorldSolidArea]s. The type
/// carries no rendering or engine dependency so world content stays testable as
/// pure Dart.
final class WorldSize {
  WorldSize({required this.width, required this.height}) {
    if (!width.isFinite || !height.isFinite) {
      throw ArgumentError('Size dimensions must be finite.');
    }
    if (width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
    if (height <= 0) {
      throw ArgumentError.value(height, 'height', 'must be positive');
    }
  }

  final double width;
  final double height;

  @override
  bool operator ==(Object other) =>
      other is WorldSize && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() => 'WorldSize($width x $height)';
}
