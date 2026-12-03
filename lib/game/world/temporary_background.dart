import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Temporary, asset-free backdrop for the game shell.
///
/// This is presentation only: it is not a map, has no tiles, collision or
/// world data, and will be replaced when the real Pathmere world lands. It
/// lives entirely inside Flame and never references Flutter widgets.
class TemporaryBackground extends PositionComponent {
  TemporaryBackground() : super(priority: -1000);

  static const Color _skyTop = Color(0xFF07090C);
  static const Color _skyMid = Color(0xFF0E1620);
  static const Color _skyBottom = Color(0xFF16242B);
  static const Color _moon = Color(0xCCD9C27A);
  static const Color _ridge = Color(0xFF0A1016);
  static const Color _tower = Color(0xFF070B0F);
  static const Color _star = Color(0x8CE6E2D3);
  static const Color _grid = Color(0x0FE6E2D3);

  static const List<Offset> _starPositions = <Offset>[
    Offset(0.06, 0.16),
    Offset(0.13, 0.30),
    Offset(0.21, 0.11),
    Offset(0.29, 0.23),
    Offset(0.37, 0.08),
    Offset(0.45, 0.19),
    Offset(0.53, 0.12),
    Offset(0.61, 0.27),
    Offset(0.68, 0.07),
    Offset(0.83, 0.14),
    Offset(0.91, 0.24),
    Offset(0.96, 0.10),
  ];

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size;
  }

  @override
  void render(Canvas canvas) {
    final width = size.x;
    final height = size.y;
    if (width <= 0 || height <= 0) {
      return;
    }

    _renderSky(canvas, width, height);
    _renderStars(canvas, width, height);
    _renderMoon(canvas, width, height);
    _renderRidge(canvas, width, height);
    _renderGroundGrid(canvas, width, height);
  }

  void _renderSky(Canvas canvas, double width, double height) {
    final bounds = Rect.fromLTWH(0, 0, width, height);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = Gradient.linear(
          Offset.zero,
          Offset(0, height),
          const <Color>[_skyTop, _skyMid, _skyBottom],
          const <double>[0, 0.55, 1],
        ),
    );
  }

  void _renderStars(Canvas canvas, double width, double height) {
    final starSize = math.max<double>(1.5, math.min(width, height) * 0.002);
    final paint = Paint()..color = _star;
    for (final position in _starPositions) {
      canvas.drawRect(
        Rect.fromLTWH(
          width * position.dx,
          height * position.dy,
          starSize,
          starSize,
        ),
        paint,
      );
    }
  }

  void _renderMoon(Canvas canvas, double width, double height) {
    final center = Offset(width * 0.76, height * 0.24);
    final radius = math.min(width, height) * 0.065;
    final glowRadius = radius * 2.6;

    canvas.drawCircle(
      center,
      glowRadius,
      Paint()
        ..shader = Gradient.radial(center, glowRadius, const <Color>[
          Color(0x33C9A227),
          Color(0x00C9A227),
        ]),
    );
    canvas.drawCircle(center, radius, Paint()..color = _moon);
  }

  void _renderRidge(Canvas canvas, double width, double height) {
    final ridge = Path()
      ..moveTo(0, height * 0.72)
      ..lineTo(width * 0.10, height * 0.66)
      ..lineTo(width * 0.19, height * 0.70)
      ..lineTo(width * 0.32, height * 0.63)
      ..lineTo(width * 0.45, height * 0.69)
      ..lineTo(width * 0.58, height * 0.65)
      ..lineTo(width * 0.72, height * 0.71)
      ..lineTo(width * 0.86, height * 0.64)
      ..lineTo(width, height * 0.68)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    canvas.drawPath(ridge, Paint()..color = _ridge);

    // Sparse ruin silhouettes keep the backdrop readable without assets.
    final towerPaint = Paint()..color = _tower;
    canvas.drawRect(
      Rect.fromLTWH(width * 0.20, height * 0.55, width * 0.030, height * 0.18),
      towerPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(width * 0.235, height * 0.50, width * 0.012, height * 0.23),
      towerPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(width * 0.64, height * 0.58, width * 0.024, height * 0.15),
      towerPaint,
    );
  }

  void _renderGroundGrid(Canvas canvas, double width, double height) {
    final gridPaint = Paint()
      ..color = _grid
      ..strokeWidth = 1;
    final spacing = math.max<double>(48.0, height / 12);
    final horizon = height * 0.68;

    for (var x = 0.0; x <= width; x += spacing) {
      canvas.drawLine(Offset(x, horizon), Offset(x, height), gridPaint);
    }
    for (var y = horizon; y <= height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }
  }
}
