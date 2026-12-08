import 'dart:ui';

import 'package:flame/components.dart';

/// Draws the green-framed arena used by the dodge-box phase.
///
/// Its rectangle is the collision area: `DodgeSimulation` clamps the soul and
/// spawns projectiles against the same width and height, so the heart can never
/// hit an invisible wall or float outside the visible frame.
class DodgeBoxComponent extends PositionComponent {
  DodgeBoxComponent({required double width, required double height})
    : super(
        size: Vector2(width, height),
        position: Vector2(-width / 2, -height / 2),
        anchor: Anchor.topLeft,
        priority: 0,
      );

  /// Frame colour of the supplied battle-box sequence.
  static const Color frameColor = Color(0xFF00C000);

  final Paint _fill = Paint()..color = const Color(0xE605070A);
  final Paint _glow = Paint()..color = frameColor.withValues(alpha: 0.18);
  final Paint _inner = Paint()
    ..color = frameColor.withValues(alpha: 0.35)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _border = Paint()
    ..color = frameColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawRect(rect.inflate(4), _glow);
    canvas.drawRect(rect, _fill);
    // A dark inset line and a bright outer frame read as a pixel-art box rather
    // than a flat rectangle.
    canvas.drawRect(rect.deflate(4), _inner);
    canvas.drawRect(rect, _border);
  }
}
