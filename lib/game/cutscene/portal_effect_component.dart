import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Procedural portal-opening visual drawn with the Canvas API.
///
/// No new assets or dependencies are used. [setOpen] drives the effect from
/// closed (0) to fully open (1), and the effect draws nothing while closed.
class PortalEffectComponent extends PositionComponent {
  PortalEffectComponent({required Vector2 position})
    : super(
        position: position,
        size: Vector2(170, 190),
        anchor: Anchor.center,
        priority: 5,
      );

  double _open = 0;

  /// Current opening amount in `[0, 1]`.
  double get openAmount => _open;

  /// Sets the opening amount, clamped to `[0, 1]`.
  void setOpen(double value) {
    _open = value.isNaN ? 0 : value.clamp(0.0, 1.0);
  }

  @override
  void render(Canvas canvas) {
    final t = _open;
    if (t <= 0.001) {
      return;
    }
    final center = Offset(size.x / 2, size.y / 2);
    final radiusX = 54 * t;
    final radiusY = 84 * t;
    final outer = Rect.fromCenter(
      center: center,
      width: radiusX * 2,
      height: radiusY * 2,
    );

    // Soft layered glow around the opening.
    for (var ring = 3; ring >= 1; ring--) {
      final glowRect = outer.inflate(ring * 9 * t);
      canvas.drawOval(
        glowRect,
        Paint()..color = Color.fromRGBO(96, 214, 255, 0.09 * t),
      );
    }

    // Dark interior that reads as an opening into another place.
    canvas.drawOval(
      outer,
      Paint()..color = Color.fromRGBO(7, 18, 40, 0.88 * t),
    );

    // Bright rim and inner energy rings.
    canvas.drawOval(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Color.fromRGBO(176, 122, 255, 0.92 * t),
    );
    canvas.drawOval(
      outer.deflate(6 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.fromRGBO(125, 232, 255, 0.75 * t),
    );
    canvas.drawOval(
      outer.deflate(17 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.fromRGBO(125, 232, 255, 0.35 * t),
    );

    // A few floating motes make the opening feel alive without random state.
    final motePaint = Paint()..color = Color.fromRGBO(206, 244, 255, 0.85 * t);
    for (var index = 0; index < 8; index++) {
      final angle = index * math.pi / 4;
      final x = center.dx + (radiusX + 9 * t) * math.cos(angle);
      final y = center.dy + (radiusY + 9 * t) * math.sin(angle);
      canvas.drawCircle(Offset(x, y), 2.2 * t + 0.8, motePaint);
    }
  }
}
