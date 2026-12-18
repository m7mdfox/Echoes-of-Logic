import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// A procedural signal light at the navigation station's interaction zone.
final class PuzzleStationComponent extends PositionComponent {
  PuzzleStationComponent({
    required this.puzzleId,
    required Vector2 position,
    bool isRepaired = false,
  }) : _isRepaired = isRepaired,
       super(position: position, size: Vector2.all(20), anchor: Anchor.center);

  final String puzzleId;
  final Paint _paint = Paint();
  bool _isRepaired;
  double _phase = 0;

  bool get isRepaired => _isRepaired;

  void markRepaired() {
    _isRepaired = true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _phase = (_phase + dt * (_isRepaired ? 1.8 : 4.2)) % (2 * math.pi);
  }

  @override
  void render(Canvas canvas) {
    final pulse = (1 + math.sin(_phase)) / 2;
    final halo = _isRepaired
        ? const Color(0xFF46DDB5)
        : const Color(0xFFF15C39);
    final core = _isRepaired
        ? const Color(0xFFADFFE9)
        : const Color(0xFFFFB351);
    final center = Offset(size.x / 2, size.y / 2);

    _paint.color = halo.withValues(alpha: 0.28 + 0.16 * pulse);
    _paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(center, 6 + 2 * pulse, _paint);

    _paint.maskFilter = null;
    _paint.color = const Color(0xFF182025);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: 9, height: 9),
      _paint,
    );
    _paint.color = core.withValues(alpha: 0.72 + 0.23 * pulse);
    canvas.drawRect(
      Rect.fromCenter(center: center, width: 5, height: 5),
      _paint,
    );
  }
}
