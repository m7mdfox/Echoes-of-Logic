import 'dart:ui';

import '../../features/exploration/domain/world_definition.dart';
import 'world_bounds.dart';

// Adapter between the engine-independent world definition and the geometry
// types the camera clamp and collision resolver already use. The domain layer
// cannot depend on `dart:ui` or Flame, so conversion lives in the engine layer.
// Both consumers take their geometry from the same definition, which keeps the
// definition the only source of world layout.

/// Engine-space playable rectangle for [definition].
WorldBounds toGameWorldBounds(WorldDefinition definition) => WorldBounds(
  left: definition.bounds.left,
  top: definition.bounds.top,
  right: definition.bounds.right,
  bottom: definition.bounds.bottom,
);

/// Engine-space solid rectangles for [definition], in definition order.
List<Rect> toSolidObstacleRects(WorldDefinition definition) =>
    List<Rect>.unmodifiable(
      definition.solidAreas.map(
        (area) => Rect.fromLTWH(area.left, area.top, area.width, area.height),
      ),
    );
