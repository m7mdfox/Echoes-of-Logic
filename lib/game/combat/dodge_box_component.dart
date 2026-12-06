import 'dart:ui';

import 'package:flame/components.dart';

/// Draws the framed rectangular arena used by the dodge-box phase.
class DodgeBoxComponent extends PositionComponent {
  DodgeBoxComponent({required double width, required double height})
    : super(
        size: Vector2(width, height),
        position: Vector2(-width / 2, -height / 2),
        anchor: Anchor.topLeft,
        priority: 0,
      );

  final Paint _fill = Paint()..color = const Color(0xAA111820);
  final Paint _border = Paint()
    ..color = const Color(0xFFC9A227)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect, _fill);
    canvas.drawRect(rect, _border);
  }
}
