import 'dart:ui';

import 'package:flame/components.dart';

import '../collision/player_collision_resolver.dart';
import '../movement/player_movement.dart';

/// Temporary player actor with placeholder pixel-art graphics.
///
/// This component owns its transform and drawing only. Movement maths lives in
/// [PlayerMovement], collision resolution is injected as
/// [PlayerCollisionResolver], and input is supplied by the game through a
/// callback so the component never depends on the joystick or Flutter widgets.
/// The starting position is supplied by the game from the validated world
/// definition spawn; the component has no implicit default.
class PlayerComponent extends PositionComponent {
  PlayerComponent({
    required PlayerMovement movement,
    required Vector2 Function() readInput,
    required PlayerCollisionResolver collisionResolver,
    required Vector2 position,
    Vector2? collisionBodySize,
    Vector2? collisionBodyOffset,
  }) : _movement = movement,
       _readInput = readInput,
       _collisionResolver = collisionResolver,
       _collisionBodySize = Vector2.copy(
         collisionBodySize ?? defaultCollisionBodySize,
       ),
       _collisionBodyOffset = Vector2.copy(
         collisionBodyOffset ?? defaultCollisionBodyOffset,
       ),
       super(
         position: position,
         size: Vector2(30, 42),
         anchor: Anchor.center,
         priority: 10,
       );

  /// Feet-sized collision body, deliberately independent of the visual size.
  static Vector2 get defaultCollisionBodySize => Vector2(18, 12);

  /// Offset from the visual center to the collision body center.
  static Vector2 get defaultCollisionBodyOffset => Vector2(0, 15);

  final PlayerMovement _movement;
  final Vector2 Function() _readInput;
  final PlayerCollisionResolver _collisionResolver;
  final Vector2 _collisionBodySize;
  final Vector2 _collisionBodyOffset;

  static const Color _cloakColor = Color(0xFF2C5F9E);
  static const Color _cloakOutline = Color(0xFF12283F);
  static const Color _hoodColor = Color(0xFF1B3A5C);
  static const Color _skinColor = Color(0xFFE0C6A8);
  static const Color _beltColor = Color(0xFF6B4A2F);
  static const Color _deviceColor = Color(0xFFC9A227);

  final Paint _shadowPaint = Paint()..color = const Color(0x55000000);
  final Paint _cloakPaint = Paint()..color = _cloakColor;
  final Paint _cloakOutlinePaint = Paint()
    ..color = _cloakOutline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final Paint _hoodPaint = Paint()..color = _hoodColor;
  final Paint _skinPaint = Paint()..color = _skinColor;
  final Paint _eyePaint = Paint()..color = const Color(0xFF101820);
  final Paint _beltPaint = Paint()..color = _beltColor;
  final Paint _devicePaint = Paint()..color = _deviceColor;

  /// Current world-space collision body, positioned around the feet.
  Rect get collisionBody {
    final centerX = position.x + _collisionBodyOffset.x;
    final centerY = position.y + _collisionBodyOffset.y;
    return Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: _collisionBodySize.x,
      height: _collisionBodySize.y,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final desiredDelta = _movement.deltaFor(_readInput(), dt);
    if (desiredDelta.isZero()) {
      return;
    }

    final resolvedDelta = _collisionResolver.resolve(
      body: collisionBody,
      delta: desiredDelta,
    );
    position.add(resolvedDelta);
  }

  @override
  void render(Canvas canvas) {
    canvas.drawOval(const Rect.fromLTWH(4, 34, 22, 7), _shadowPaint);

    final cloak = Path()
      ..moveTo(15, 12)
      ..lineTo(27, 24)
      ..lineTo(24, 40)
      ..lineTo(6, 40)
      ..lineTo(3, 24)
      ..close();
    canvas.drawPath(cloak, _cloakPaint);
    canvas.drawPath(cloak, _cloakOutlinePaint);

    canvas.drawRect(const Rect.fromLTWH(6, 28, 18, 3), _beltPaint);
    canvas.drawRect(const Rect.fromLTWH(23, 24, 4, 5), _devicePaint);

    canvas.drawCircle(const Offset(15, 10), 8, _hoodPaint);
    canvas.drawCircle(const Offset(15, 11), 5.5, _skinPaint);
    canvas.drawRect(const Rect.fromLTWH(12, 10, 1.5, 2), _eyePaint);
    canvas.drawRect(const Rect.fromLTWH(16.5, 10, 1.5, 2), _eyePaint);
  }
}
