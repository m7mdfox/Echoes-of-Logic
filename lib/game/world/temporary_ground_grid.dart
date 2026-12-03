import 'dart:ui';

import 'package:flame/components.dart';

/// Temporary world-space ground reference for camera/movement feedback.
///
/// This is a procedural grid, not a map: it has no tiles, data, bounds or
/// collision. It exists only so movement is visible while the camera follows
/// the placeholder player.
class TemporaryGroundGrid extends PositionComponent {
  TemporaryGroundGrid()
    : super(size: Vector2.all(2400), anchor: Anchor.center, priority: -900);

  static const double _spacing = 96;

  final Paint _gridPaint = Paint()
    ..color = const Color(0x14E6E2D3)
    ..strokeWidth = 1;

  @override
  void render(Canvas canvas) {
    for (var x = 0.0; x <= size.x; x += _spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.y), _gridPaint);
    }
    for (var y = 0.0; y <= size.y; y += _spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.x, y), _gridPaint);
    }
  }
}
