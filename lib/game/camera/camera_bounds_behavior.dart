import 'package:flame/camera.dart';
import 'package:flame/components.dart';

import '../world/world_bounds.dart';

/// Pure, zoom-aware camera clamp.
///
/// Flame's `setBounds(..., considerViewport: true)` does not account for the
/// viewfinder zoom in this version, so the visible world size is calculated
/// explicitly from the viewport size and zoom instead.
class CameraClamp {
  const CameraClamp({required this.worldBounds});

  final WorldBounds worldBounds;

  /// Returns the clamped viewfinder center for the given [center].
  ///
  /// The viewfinder position is the world point shown at the viewport anchor
  /// (the center by default). When the visible world is smaller than the world
  /// on an axis, the camera is centered on that axis.
  Vector2 clampCenter({
    required Vector2 center,
    required Vector2 viewportSize,
    required double zoom,
    double anchorX = 0.5,
    double anchorY = 0.5,
  }) {
    if (!zoom.isFinite ||
        zoom <= 0 ||
        viewportSize.x <= 0 ||
        viewportSize.y <= 0) {
      return center.clone();
    }

    final visibleWidth = viewportSize.x / zoom;
    final visibleHeight = viewportSize.y / zoom;

    return Vector2(
      _clampAxis(
        center: center.x,
        visibleSize: visibleWidth,
        worldStart: worldBounds.left,
        worldEnd: worldBounds.right,
        anchor: anchorX,
      ),
      _clampAxis(
        center: center.y,
        visibleSize: visibleHeight,
        worldStart: worldBounds.top,
        worldEnd: worldBounds.bottom,
        anchor: anchorY,
      ),
    );
  }

  static double _clampAxis({
    required double center,
    required double visibleSize,
    required double worldStart,
    required double worldEnd,
    required double anchor,
  }) {
    final worldSize = worldEnd - worldStart;
    if (visibleSize >= worldSize) {
      // The world is smaller than the visible area on this axis: center it.
      return (worldStart + worldEnd) / 2 + (anchor - 0.5) * visibleSize;
    }

    final minCenter = worldStart + anchor * visibleSize;
    final maxCenter = worldEnd - (1 - anchor) * visibleSize;
    return center.clamp(minCenter, maxCenter);
  }
}

/// Applies [CameraClamp] after the camera's follow behavior has run.
///
/// Attach this to `camera.viewfinder` with a higher priority than
/// [FollowBehavior] so the clamp is applied to the followed position.
class CameraBoundsBehavior extends Component {
  CameraBoundsBehavior({required CameraClamp clamp, super.priority = 1000})
    : _clamp = clamp;

  final CameraClamp _clamp;

  @override
  void update(double dt) {
    super.update(dt);

    final viewfinder = parent;
    if (viewfinder is! Viewfinder) {
      return;
    }

    final camera = viewfinder.camera;
    final current = viewfinder.position;
    final clamped = _clamp.clampCenter(
      center: current,
      viewportSize: camera.viewport.virtualSize,
      zoom: viewfinder.zoom,
      anchorX: viewfinder.anchor.x,
      anchorY: viewfinder.anchor.y,
    );

    if ((clamped.x - current.x).abs() > 1e-9 ||
        (clamped.y - current.y).abs() > 1e-9) {
      viewfinder.position = clamped;
    }
  }
}
