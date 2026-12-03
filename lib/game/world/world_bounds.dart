import 'dart:ui';

import 'package:flame/components.dart' show Vector2;

/// Engine-space playable world rectangle.
///
/// This is derived from the domain `WorldDefinition` by
/// `toGameWorldBounds` in `world_geometry.dart`; it is not an independent
/// source of world dimensions. Coordinates use the same world-space convention
/// as the rest of the game, with positive Y pointing down.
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
