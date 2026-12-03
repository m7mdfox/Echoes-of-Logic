import 'package:flame/components.dart';

/// Pure movement calculation for the player.
///
/// This class owns speed and direction normalisation only; it has no rendering,
/// input or component lifecycle concerns, which keeps movement testable in
/// isolation.
class PlayerMovement {
  const PlayerMovement({this.speed = defaultSpeed});

  /// Logical pixels per second at full joystick deflection.
  static const double defaultSpeed = 160;

  final double speed;

  /// Returns the world-space displacement for [input] over [dt] seconds.
  ///
  /// Input shorter than the unit circle is preserved so the joystick remains
  /// analog. Input beyond it is normalised, ensuring diagonal movement is not
  /// faster than cardinal movement.
  Vector2 deltaFor(Vector2 input, double dt) {
    if (dt <= 0 || input.isZero()) {
      return Vector2.zero();
    }

    final direction = input.clone();
    if (direction.length2 > 1) {
      direction.normalize();
    }
    return direction * (speed * dt);
  }
}
