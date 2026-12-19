import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../features/cutscene/domain/opening_cutscene.dart';

/// Draws the existing `opening.png` background at the cutscene's native size.
///
/// The camera fits this fixed scene into the viewport, so the image keeps its
/// aspect ratio and original composition on every landscape screen.
class OpeningCutsceneBackground extends PositionComponent {
  OpeningCutsceneBackground({required this.image})
    : super(
        position: Vector2.zero(),
        size: Vector2(
          OpeningCutsceneTimeline.sceneWidth,
          OpeningCutsceneTimeline.sceneHeight,
        ),
        anchor: Anchor.topLeft,
        priority: -1000,
      );

  final ui.Image image;

  @override
  void render(ui.Canvas canvas) {
    final source = ui.Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final destination = ui.Rect.fromLTWH(0, 0, size.x, size.y);
    canvas.drawImageRect(
      image,
      source,
      destination,
      ui.Paint()..filterQuality = ui.FilterQuality.none,
    );
  }
}
