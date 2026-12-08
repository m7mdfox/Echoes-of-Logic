import 'dart:ui';

import 'package:flame/components.dart';

/// Renders one active dodge-box projectile.
class ProjectileComponent extends CircleComponent {
  ProjectileComponent({required this.projectileId, required double radius})
    : super(
        radius: radius,
        anchor: Anchor.center,
        priority: 5,
        paint: Paint()..color = projectileColor,
      );

  /// Pale projectile, readable against both the green frame and the red heart.
  static const Color projectileColor = Color(0xFFE6E2D3);

  final int projectileId;

  void sync({required double x, required double y}) {
    position.setValues(x, y);
  }
}
