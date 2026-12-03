import 'dart:ui';

import 'package:flame/components.dart';

/// Temporary development-only solid obstacle bounds.
///
/// These rectangles are the authoritative collision geometry for the current
/// phase. They are deliberately plain data, separate from rendering, so the
/// collision resolver never depends on [SolidObstacle] and the layout can later
/// be replaced by authored map data.
///
/// These are placeholders for collision testing, not Pathmere content.
const List<Rect> developmentSolidObstacleBounds = <Rect>[
  Rect.fromLTWH(-360, -210, 120, 80),
  Rect.fromLTWH(180, 120, 90, 150),
  Rect.fromLTWH(-90, 240, 180, 60),
];

/// Visual placeholder for a solid obstacle.
///
/// The component only draws its [bounds]; collision is resolved elsewhere from
/// the same immutable rectangle data.
class SolidObstacle extends PositionComponent {
  SolidObstacle({required this.bounds, super.priority = -100})
    : super(
        position: Vector2(bounds.left, bounds.top),
        size: Vector2(bounds.width, bounds.height),
        anchor: Anchor.topLeft,
      );

  final Rect bounds;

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
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect, _fillPaint);
    canvas.drawRect(rect.deflate(1), _edgePaint);
    canvas.drawRect(Rect.fromLTWH(3, size.y - 8, size.x - 6, 5), _mossPaint);
  }
}
