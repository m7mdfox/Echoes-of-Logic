import 'dart:ui' show Canvas, Color, Offset, Paint, Size;

import 'package:flame/components.dart';

/// Full-viewport black overlay used to hide a scene switch.
///
/// The overlay is mounted on the camera viewport (not the world) so it covers
/// the whole game viewport regardless of camera position or zoom. [opacity] is
/// driven by the game's scene fade timeline; nothing here depends on Flutter
/// widgets.
class SceneFadeOverlay extends PositionComponent {
  SceneFadeOverlay()
    : super(anchor: Anchor.topLeft, priority: _overlayPriority);

  /// Above the joystick and all world content.
  static const int _overlayPriority = 100000;

  /// Current opacity in the 0..1 range. Fully transparent draws nothing.
  double opacity = 0;

  final Paint _paint = Paint();

  @override
  void render(Canvas canvas) {
    if (opacity <= 0) {
      return;
    }
    final game = findGame();
    if (game == null) {
      return;
    }
    final gameSize = game.size;
    if (gameSize.x <= 0 || gameSize.y <= 0) {
      return;
    }
    _paint.color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0));
    canvas.drawRect(Offset.zero & Size(gameSize.x, gameSize.y), _paint);
  }
}
