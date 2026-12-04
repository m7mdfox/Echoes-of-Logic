import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../features/characters/domain/character_facing.dart';

/// Pure, frame-rate-independent trailing-follow helper for a companion.
///
/// The helper owns no state and no Flame lifecycle; it only computes the
/// target position and the smoothed step for a given frame. Keeping this logic
/// here (rather than inside a component) makes it unit-testable without a
/// game loop.
class CompanionFollow {
  const CompanionFollow._();

  /// Distance kept between the companion and the protagonist along the
  /// protagonist's last facing direction.
  static const double defaultFollowDistance = 48.0;

  /// Exponential smoothing rate (per second) applied to the remaining offset.
  static const double defaultFollowSpeed = 6.0;

  /// Distance at which the companion stops moving to avoid jitter.
  static const double defaultStopDistance = 4.0;

  /// World-space direction vector for [facing] (positive Y points down).
  static Vector2 directionFor(CharacterFacing facing) {
    switch (facing.value) {
      case 'down':
        return Vector2(0, 1);
      case 'up':
        return Vector2(0, -1);
      case 'left':
        return Vector2(-1, 0);
      case 'right':
        return Vector2(1, 0);
      default:
        return Vector2(0, 1);
    }
  }

  /// Target position kept [distance] behind the protagonist along its facing.
  static Vector2 targetBehind(
    Vector2 protagonistPosition,
    CharacterFacing facing, {
    double distance = defaultFollowDistance,
  }) {
    final direction = directionFor(facing);
    return protagonistPosition - direction * distance;
  }

  /// Frame-rate-independent smoothed step toward [desired].
  ///
  /// Returns the displacement to apply this frame. A [dt] of zero yields no
  /// movement.
  static Vector2 smoothStep(
    Vector2 desired,
    double dt, {
    double speed = defaultFollowSpeed,
  }) {
    if (dt <= 0 || desired.isZero()) {
      return Vector2.zero();
    }
    final factor = 1.0 - math.exp(-speed * dt);
    final clamped = factor.clamp(0.0, 1.0);
    return desired * clamped;
  }
}
