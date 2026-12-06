import 'dart:ui';

import 'package:flame/components.dart';

/// Renders one active dodge-box projectile.
class ProjectileComponent extends CircleComponent {
  ProjectileComponent({required this.projectileId, required double radius})
    : super(
        radius: radius,
        anchor: Anchor.center,
        priority: 5,
        paint: Paint()..color = const Color(0xFFC9A227),
      );

  final int projectileId;

  void sync({required double x, required double y}) {
    position.setValues(x, y);
  }
}
