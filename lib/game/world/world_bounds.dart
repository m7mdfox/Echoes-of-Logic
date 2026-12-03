import 'dart:ui';

import 'package:flame/components.dart' show Vector2;

/// Temporary development world dimensions in world units.
///
/// These are placeholders for collision and camera work, not final Pathmere
/// map dimensions. Replace them when authored map data is introduced.
const double developmentWorldWidth = 1200;
const double developmentWorldHeight = 900;

/// Creates the temporary development world bounds, centered on (0, 0).
WorldBounds createDevelopmentWorldBounds() => WorldBounds.centered(
  width: developmentWorldWidth,
  height: developmentWorldHeight,
);

/// Immutable, validated playable world rectangle.
///
/// This is shared configuration rather than a Flame component: collision,
/// camera and future map loading can all depend on it without depending on
/// rendering. Coordinates use the same world-space convention as the rest of
/// the game, with positive Y pointing down.
class WorldBounds {
  WorldBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  }) {
    if (!left.isFinite ||
        !top.isFinite ||
        !right.isFinite ||
        !bottom.isFinite) {
      throw ArgumentError('World bounds must be finite.');
    }
    if (right <= left) {
      throw ArgumentError.value(
        right,
        'right',
        'must be greater than left ($left)',
      );
    }
    if (bottom <= top) {
      throw ArgumentError.value(
        bottom,
        'bottom',
        'must be greater than top ($top)',
      );
    }
  }

  /// Creates bounds of [width] x [height] centered on the world origin.
  factory WorldBounds.centered({
    required double width,
    required double height,
  }) {
    if (!width.isFinite || width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive and finite');
    }
    if (!height.isFinite || height <= 0) {
      throw ArgumentError.value(
        height,
        'height',
        'must be positive and finite',
      );
    }
    return WorldBounds(
      left: -width / 2,
      top: -height / 2,
      right: width / 2,
      bottom: height / 2,
    );
  }

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;

  /// World-space center of the playable area.
  Vector2 get center => Vector2((left + right) / 2, (top + bottom) / 2);

  /// Immutable rectangle representation for collision and camera maths.
  Rect get rect => Rect.fromLTRB(left, top, right, bottom);
}
