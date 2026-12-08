import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/app_theme.dart';

/// Analog movement pad for the dodge phase.
///
/// It occupies its own reserved region in the battle HUD, so it can never cover
/// the battle box, the soul or a projectile. The widget only reports a
/// normalized direction; `DodgeSimulation` remains the single owner of movement.
class BattleMovePad extends StatefulWidget {
  const BattleMovePad({
    super.key,
    required this.onChanged,
    required this.active,
  });

  /// Receives the analog direction, normalized to the unit circle.
  final ValueChanged<Offset> onChanged;

  /// Whether the dodge phase is accepting input.
  final bool active;

  @override
  State<BattleMovePad> createState() => _BattleMovePadState();
}

class _BattleMovePadState extends State<BattleMovePad> {
  Offset _vector = Offset.zero;
  Size _size = Size.zero;

  void _update(Offset local) {
    final side = math.min(_size.width, _size.height);
    if (side <= 0) {
      return;
    }
    final radius = side / 2;
    final centre = Offset(_size.width / 2, _size.height / 2);
    var delta = local - centre;
    final distance = delta.distance;
    if (distance > radius) {
      delta = delta * (radius / distance);
    }
    final vector = delta / radius;
    if (vector != _vector) {
      setState(() => _vector = vector);
    }
    widget.onChanged(vector);
  }

  void _release() {
    if (_vector != Offset.zero) {
      setState(() => _vector = Offset.zero);
    }
    widget.onChanged(Offset.zero);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return IgnorePointer(
          ignoring: !widget.active,
          child: GestureDetector(
            key: const Key('battle-move-pad'),
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) => _update(details.localPosition),
            onPanUpdate: (details) => _update(details.localPosition),
            onPanEnd: (_) => _release(),
            onPanCancel: _release,
            child: CustomPaint(
              painter: _MovePadPainter(vector: _vector, active: widget.active),
              size: Size.infinite,
            ),
          ),
        );
      },
    );
  }
}

class _MovePadPainter extends CustomPainter {
  const _MovePadPainter({required this.vector, required this.active});

  final Offset vector;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) {
      return;
    }
    final centre = Offset(size.width / 2, size.height / 2);
    final radius = side / 2 - 2;
    final accent = active ? AppColors.ember : AppColors.mist;

    canvas.drawCircle(
      centre,
      radius,
      Paint()..color = AppColors.voidBlack.withValues(alpha: 0.55),
    );
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..color = accent.withValues(alpha: active ? 0.85 : 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 2 : 1,
    );
    canvas.drawCircle(
      centre,
      radius * 0.42,
      Paint()
        ..color = accent.withValues(alpha: active ? 0.28 : 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final knob = centre + vector * radius * 0.58;
    canvas.drawCircle(
      knob,
      radius * 0.30,
      Paint()
        ..color = AppColors.parchment.withValues(alpha: active ? 0.9 : 0.4),
    );
  }

  @override
  bool shouldRepaint(_MovePadPainter oldDelegate) =>
      oldDelegate.vector != vector || oldDelegate.active != active;
}
