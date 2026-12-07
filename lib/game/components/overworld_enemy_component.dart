import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../features/exploration/domain/world_enemy_placement.dart';

/// Overworld representation of one authored enemy placement.
///
/// No enemy art exists yet, so the component draws a corrupted node as a
/// pulsing violet diamond with a glowing ring: a placeholder hazard mark that
/// reads as "something is wrong here" without adding binary assets. It sits
/// below NPCs and the player in draw order so the protagonist always walks in
/// front of it.
///
/// The component owns no behaviour beyond its pulse: contact is detected by the
/// engine from [hitboxRect], and the battle itself lives in the application
/// layer.
class OverworldEnemyComponent extends PositionComponent {
  OverworldEnemyComponent({required this.placement})
    : super(
        position: Vector2(placement.position.x, placement.position.y),
        size: Vector2(placement.hitboxSize.width, placement.hitboxSize.height),
        anchor: Anchor.center,
        priority: 6,
      );

  /// Draw order of an overworld enemy: above the map and solids, below NPCs,
  /// Turin and the player.
  static const int drawPriority = 6;

  static const double _pulseSpeed = 2.4;
  static const Color _glowColor = Color(0xFF7C4DFF);
  static const Color _ringColor = Color(0xFFB388FF);
  static const Color _coreColor = Color(0xFFE1BEE7);

  /// The authored placement this component stands for.
  final WorldEnemyPlacement placement;

  double _elapsed = 0;

  /// Contact area in world coordinates, derived from [placement].
  Rect get hitboxRect => placement.hitboxRect;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
  }

  @override
  void render(Canvas canvas) {
    final pulse = 0.5 + 0.5 * math.sin(_elapsed * _pulseSpeed);
    final halfWidth = size.x / 2;
    final halfHeight = size.y / 2;
    final center = Offset(halfWidth, halfHeight);

    canvas.drawCircle(
      center,
      halfWidth * (1 + 0.08 * pulse),
      Paint()..color = _glowColor.withValues(alpha: 0.16 + 0.12 * pulse),
    );

    final diamond = Path()
      ..moveTo(halfWidth, 0)
      ..lineTo(size.x, halfHeight)
      ..lineTo(halfWidth, size.y)
      ..lineTo(0, halfHeight)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()
        ..color = _ringColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final core = halfWidth * (0.22 + 0.1 * pulse);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: core, height: core),
      Paint()..color = _coreColor,
    );
  }
}
