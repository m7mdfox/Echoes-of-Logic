import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

/// A glowing rune marker for an uncollected overworld item.
final class ItemPickupComponent extends PositionComponent {
  ItemPickupComponent({required this.pickupId, required Vector2 position})
    : super(position: position, size: Vector2(24, 24), anchor: Anchor.center);

  final String pickupId;
  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final pulse = 0.65 + 0.35 * math.sin(_elapsed * 4);
    final center = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(
      center,
      15,
      Paint()
        ..color = const Color(0xFF7DE8FF).withValues(alpha: 0.12 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(
      center,
      7,
      Paint()..color = const Color(0xFF102A33).withValues(alpha: 0.9),
    );
    canvas.drawCircle(
      center,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF7DE8FF).withValues(alpha: pulse),
    );
    final rune = Path()
      ..moveTo(center.dx, center.dy - 3.5)
      ..lineTo(center.dx + 3.5, center.dy)
      ..lineTo(center.dx, center.dy + 3.5)
      ..lineTo(center.dx - 3.5, center.dy)
      ..close();
    canvas.drawPath(rune, Paint()..color = const Color(0xFFFFE28A));
  }
}
