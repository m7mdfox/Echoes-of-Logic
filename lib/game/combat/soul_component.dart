import 'dart:ui';

import 'package:flame/components.dart';

/// Renders the player's soul at the simulation's centered coordinates.
class SoulComponent extends CircleComponent {
  SoulComponent({required double radius})
    : super(
        radius: radius,
        anchor: Anchor.center,
        priority: 10,
        paint: Paint()..color = const Color(0xFFE6E2D3),
      );

  void sync({required double x, required double y, required bool blinking}) {
    position.setValues(x, y);
    paint.color = blinking
        ? const Color(0xFFE6E2D3).withValues(alpha: 0.35)
        : const Color(0xFFE6E2D3);
  }
}
