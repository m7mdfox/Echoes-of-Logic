/// Engine-independent world-space coordinate in world units.
///
/// Positive Y points down, matching the game's existing world convention. The
/// type deliberately has no dependency on `dart:ui`, Flutter or Flame, so world
/// definitions stay testable as pure Dart.
final class WorldPoint {
  const WorldPoint({required this.x, required this.y});

  final double x;
  final double y;

  bool get isFinite => x.isFinite && y.isFinite;

  @override
  bool operator ==(Object other) =>
      other is WorldPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'WorldPoint($x, $y)';
}
