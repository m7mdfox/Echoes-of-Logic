import 'dart:ui';

import 'package:flame/components.dart';

/// Renders the player's soul at the simulation's centered coordinates.
///
/// The soul is the red heart from the reference; blinking during invulnerability
/// is the existing i-frame feedback and is unchanged.
class SoulComponent extends CircleComponent {
  SoulComponent({required double radius})
    : super(
        radius: radius,
        anchor: Anchor.center,
        priority: 10,
        paint: Paint()..color = heartColor,
      );

  /// Heart colour used while the soul is vulnerable.
  static const Color heartColor = Color(0xFFFF3B3B);

  void sync({required double x, required double y, required bool blinking}) {
    position.setValues(x, y);
    paint.color = blinking ? heartColor.withValues(alpha: 0.35) : heartColor;
  }
}
