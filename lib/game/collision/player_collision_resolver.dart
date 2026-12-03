import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../world/world_bounds.dart';

/// Pure axis-separated AABB collision resolver for the player's feet body.
///
/// The resolver is independent of Flame components and rendering. It accepts
/// the current world-space body rectangle, a requested displacement and an
/// immutable collection of solid obstacle rectangles, then returns the
/// displacement that can actually be applied.
///
/// X and Y are resolved separately, which allows the body to slide along
/// obstacle edges and world boundaries. Large displacements are split into
/// substeps so diagonal movement cannot tunnel through thin geometry.
class PlayerCollisionResolver {
  PlayerCollisionResolver({
    required WorldBounds worldBounds,
    required Iterable<Rect> obstacles,
    double maxSubstepDistance = 8,
  }) : _worldBounds = worldBounds,
       _obstacles = List<Rect>.unmodifiable(obstacles),
       _maxSubstepDistance = maxSubstepDistance {
    if (!maxSubstepDistance.isFinite || maxSubstepDistance <= 0) {
      throw ArgumentError.value(
        maxSubstepDistance,
        'maxSubstepDistance',
        'must be positive and finite',
      );
    }
  }

  final WorldBounds _worldBounds;
  final List<Rect> _obstacles;
  final double _maxSubstepDistance;

  WorldBounds get worldBounds => _worldBounds;

  /// Sub-pixel contact tolerance used only to keep flush contact stable.
  ///
  /// Translating a rectangle can leave its reconstructed edge a few
  /// floating-point units away from an obstacle edge. Treating that as
  /// contact, rather than penetration, prevents the next substep from
  /// skipping the obstacle. The tolerance is far below visible distance and
  /// never permits meaningful overlap. The Float32 position boundary is
  /// handled separately by [_float32Clearance].
  static const double _contactTolerance = 1e-9;

  /// Round-to-nearest unit roundoff for a Float32 value.
  ///
  /// Flame's [Vector2] stores its components in a `Float32List`, so both the
  /// player position and the returned displacement are rounded to this
  /// precision on the way back into the component.
  static const double _float32UnitRoundoff = 1 / 16777216;

  /// Fraction of the axis clearance used in directional perpendicular overlap
  /// checks (`0.5 * clearance` bounds the Float32 roundoff, `1.0 * clearance`
  /// is where a snapped edge sits, so `0.75` catches rounding without snagging).
  static const double _overlapClearanceFactor = 0.75;

  /// Returns the displacement that can be applied to [body].
  ///
  /// [body] must be in world space. The returned vector is never larger than
  /// [delta] and keeps the body inside the world and outside all obstacles,
  /// assuming the body starts in a valid position. Obstacle contact is
  /// deliberately snapped a scale-aware distance *outside* the obstacle so the
  /// result survives the Float32 conversion applied by `PlayerComponent`. The
  /// crossing threshold includes that clearance too, so a substep that stops
  /// just short of an edge is snapped out before Float32 rounding can push it
  /// inside.
  Vector2 resolve({required Rect body, required Vector2 delta}) {
    if (delta.isZero()) {
      return Vector2.zero();
    }

    final width = body.width;
    final height = body.height;
    final steps = _substepCount(delta);
    final stepX = delta.x / steps;
    final stepY = delta.y / steps;

    // Bound the coordinate magnitudes touched by each axis. The world bounds
    // dominate for valid bodies; the body edges and one body extent cover the
    // component origin even when the body is seated away from its position.
    final xScale =
        math.max(
          math.max(_worldBounds.left.abs(), _worldBounds.right.abs()),
          math.max(body.left.abs(), body.right.abs()),
        ) +
        width;
    final yScale =
        math.max(
          math.max(_worldBounds.top.abs(), _worldBounds.bottom.abs()),
          math.max(body.top.abs(), body.bottom.abs()),
        ) +
        height;

    final xClearance = _float32Clearance(xScale, delta.x.abs());
    final yClearance = _float32Clearance(yScale, delta.y.abs());

    var left = body.left;
    var top = body.top;
    var appliedX = 0.0;
    var appliedY = 0.0;

    for (var step = 0; step < steps; step++) {
      final nextLeft = _resolveX(
        left: left,
        top: top,
        width: width,
        height: height,
        dx: stepX,
        xClearance: xClearance,
        yClearance: yClearance,
        appliedY: appliedY,
      );
      if (nextLeft != left) {
        appliedX += nextLeft - left;
        left = nextLeft;
      }

      final nextTop = _resolveY(
        left: left,
        top: top,
        width: width,
        height: height,
        dy: stepY,
        xClearance: xClearance,
        yClearance: yClearance,
        appliedX: appliedX,
      );
      if (nextTop != top) {
        appliedY += nextTop - top;
        top = nextTop;
      }
    }

    return Vector2(appliedX, appliedY);
  }

  int _substepCount(Vector2 delta) {
    final distance = delta.length;
    if (distance <= _maxSubstepDistance) {
      return 1;
    }
    return (distance / _maxSubstepDistance).ceil();
  }

  /// Outward gap left between a blocked body edge and the obstacle edge.
  ///
  /// Both the returned displacement and the stored player position are
  /// rounded to Float32. For values of magnitude `m`, each round-to-nearest
  /// conversion can move the reconstructed contact edge by up to
  /// `m * 2^-24`. The displacement magnitude is bounded by [deltaMagnitude],
  /// and the resulting position magnitude is bounded by [coordinateScale].
  /// Doubling their sum guarantees the final edge is outside the obstacle
  /// even when both roundings point into it. The extra unit keeps the gap
  /// positive for coordinates close to the origin, where Float32 spacing is
  /// negligible but strict non-penetration is still required.
  ///
  /// This is scale-aware rather than a fixed epsilon: it grows with the world
  /// coordinate and displacement magnitudes, exactly as Float32 precision
  /// degrades. For the current 1200 x 900 world and realistic frame
  /// displacements it stays well below 1e-3 world units, and it remains
  /// correct at larger coordinates by accepting the correspondingly larger
  /// Float32 quantum. The same value is included in the obstacle crossing
  /// threshold, so a target that stops just short of an edge still snaps out.
  static double _float32Clearance(
    double coordinateScale,
    double deltaMagnitude,
  ) {
    return 2 * _float32UnitRoundoff * (coordinateScale + deltaMagnitude + 1.0);
  }

  /// Resolves horizontal movement and returns the new body left edge.
  ///
  /// The body width and height are supplied separately so each substep uses
  /// the original dimensions. Rebuilding the rectangle from a scalar origin
  /// and those fixed dimensions avoids the drift caused by translating both
  /// edges independently. The crossing test includes [xClearance], so a target
  /// that stops inside the clearance band short of an edge is also treated as
  /// contact.
  double _resolveX({
    required double left,
    required double top,
    required double width,
    required double height,
    required double dx,
    required double xClearance,
    required double yClearance,
    required double appliedY,
  }) {
    final world = _worldBounds;
    if (width >= world.width) {
      // The body cannot fit horizontally; center it deterministically.
      return world.center.x - width / 2;
    }

    var targetLeft = left + dx;
    if (targetLeft < world.left) {
      targetLeft = world.left;
    } else if (targetLeft + width > world.right) {
      targetLeft = world.right - width;
    }

    final verticalReach = yClearance * _overlapClearanceFactor;
    if (dx > 0) {
      final bodyRight = left + width;
      for (final obstacle in _obstacles) {
        if (!_overlapsVertically(
          top,
          height,
          obstacle,
          appliedY: appliedY,
          clearance: verticalReach,
        )) {
          continue;
        }
        if (bodyRight <= obstacle.left + _contactTolerance &&
            targetLeft + width >= obstacle.left - xClearance) {
          targetLeft = obstacle.left - width - xClearance;
        }
      }
    } else if (dx < 0) {
      for (final obstacle in _obstacles) {
        if (!_overlapsVertically(
          top,
          height,
          obstacle,
          appliedY: appliedY,
          clearance: verticalReach,
        )) {
          continue;
        }
        if (left >= obstacle.right - _contactTolerance &&
            targetLeft <= obstacle.right + xClearance) {
          targetLeft = obstacle.right + xClearance;
        }
      }
    }

    // Never turn a blocked step into movement away from the requested
    // direction. This keeps repeated calls stable when the body already sits
    // within the Float32 clearance gap.
    if (dx > 0 && targetLeft < left) {
      targetLeft = left;
    } else if (dx < 0 && targetLeft > left) {
      targetLeft = left;
    }

    return targetLeft;
  }

  /// Resolves vertical movement and returns the new body top edge.
  ///
  /// Uses the same fixed-dimension reconstruction and Float32 clearance as
  /// [_resolveX].
  double _resolveY({
    required double left,
    required double top,
    required double width,
    required double height,
    required double dy,
    required double xClearance,
    required double yClearance,
    required double appliedX,
  }) {
    final world = _worldBounds;
    if (height >= world.height) {
      // The body cannot fit vertically; center it deterministically.
      return world.center.y - height / 2;
    }

    var targetTop = top + dy;
    if (targetTop < world.top) {
      targetTop = world.top;
    } else if (targetTop + height > world.bottom) {
      targetTop = world.bottom - height;
    }

    final horizontalReach = xClearance * _overlapClearanceFactor;
    if (dy > 0) {
      final bodyBottom = top + height;
      for (final obstacle in _obstacles) {
        if (!_overlapsHorizontally(
          left,
          width,
          obstacle,
          appliedX: appliedX,
          clearance: horizontalReach,
        )) {
          continue;
        }
        if (bodyBottom <= obstacle.top + _contactTolerance &&
            targetTop + height >= obstacle.top - yClearance) {
          targetTop = obstacle.top - height - yClearance;
        }
      }
    } else if (dy < 0) {
      for (final obstacle in _obstacles) {
        if (!_overlapsHorizontally(
          left,
          width,
          obstacle,
          appliedX: appliedX,
          clearance: horizontalReach,
        )) {
          continue;
        }
        if (top >= obstacle.bottom - _contactTolerance &&
            targetTop <= obstacle.bottom + yClearance) {
          targetTop = obstacle.bottom + yClearance;
        }
      }
    }

    if (dy > 0 && targetTop < top) {
      targetTop = top;
    } else if (dy < 0 && targetTop > top) {
      targetTop = top;
    }

    return targetTop;
  }

  static bool _overlapsVertically(
    double top,
    double height,
    Rect obstacle, {
    required double appliedY,
    required double clearance,
  }) {
    final bottomReach = appliedY > 0 ? top + height + clearance : top + height;
    final topReach = appliedY < 0 ? top - clearance : top;
    return bottomReach > obstacle.top && topReach < obstacle.bottom;
  }

  static bool _overlapsHorizontally(
    double left,
    double width,
    Rect obstacle, {
    required double appliedX,
    required double clearance,
  }) {
    final rightReach = appliedX > 0 ? left + width + clearance : left + width;
    final leftReach = appliedX < 0 ? left - clearance : left;
    return rightReach > obstacle.left && leftReach < obstacle.right;
  }
}
