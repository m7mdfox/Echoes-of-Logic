import 'dart:ui';

import 'package:flame/components.dart';

/// Visual placeholder for a solid obstacle.
///
/// The component only draws its [bounds]; collision is resolved elsewhere from
/// the same immutable rectangle data, which is derived from the domain
/// `WorldDefinition` by `toSolidObstacleRects` in `world_geometry.dart`.
class SolidObstacle extends PositionComponent {
  SolidObstacle({
    required this.bounds,
    this.debugVisible = true,
    super.priority = -100,
  }) : super(
         position: Vector2(bounds.left, bounds.top),
         size: Vector2(bounds.width, bounds.height),
         anchor: Anchor.topLeft,
       );

  final Rect bounds;

  /// Whether the placeholder collision rectangle is drawn. Defaults to `true`
  /// for the procedural world; set to `false` when real map art is rendered so
  /// the debug boxes do not obscure the pixel art.
  final bool debugVisible;

  static const Color _stone = Color(0xFF2A3138);
  static const Color _stoneEdge = Color(0xFF4B5762);
  static const Color _moss = Color(0xFF2F4A38);

  final Paint _fillPaint = Paint()..color = _stone;
  final Paint _edgePaint = Paint()
    ..color = _stoneEdge
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final Paint _mossPaint = Paint()..color = _moss;

  @override
  void render(Canvas canvas) {
    if (!debugVisible) {
      return;
    }
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect, _fillPaint);
    canvas.drawRect(rect.deflate(1), _edgePaint);
    canvas.drawRect(Rect.fromLTWH(3, size.y - 8, size.x - 6, 5), _mossPaint);
  }
}
