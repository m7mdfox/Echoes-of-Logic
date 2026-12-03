import 'dart:ui';

import 'package:flame/components.dart';

import '../movement/player_movement.dart';

/// Temporary player actor with placeholder pixel-art graphics.
///
/// This component owns its transform and drawing only. Movement maths lives in
/// [PlayerMovement], and input is supplied by the game through a callback so the
/// component never depends on the joystick or Flutter widgets.
class PlayerComponent extends PositionComponent {
  PlayerComponent({
    required PlayerMovement movement,
    required Vector2 Function() readInput,
    super.position,
  }) : _movement = movement,
       _readInput = readInput,
       super(size: Vector2(30, 42), anchor: Anchor.center, priority: 10);

  final PlayerMovement _movement;
  final Vector2 Function() _readInput;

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

  @override
  void update(double dt) {
    super.update(dt);
    position.add(_movement.deltaFor(_readInput(), dt));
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
