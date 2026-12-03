import 'world_bounds.dart';
import 'world_definition.dart';
import 'world_point.dart';
import 'world_solid_area.dart';

/// Identity of the temporary development world.
const String developmentWorldId = 'development-world';

/// Temporary development world, not Pathmere content.
///
/// These values preserve the Phase 2C placeholders used for movement, collision
/// and camera work: a 1200 x 900 world centered on the origin, a spawn at the
/// origin and the same three solid rectangles. Replace this whole definition
/// when authored map data is approved; nothing else should know its contents.
WorldDefinition createDevelopmentWorldDefinition() => WorldDefinition(
  id: developmentWorldId,
  bounds: WorldBounds.centered(width: 1200, height: 900),
  spawnPoint: const WorldPoint(x: 0, y: 0),
  solidAreas: <WorldSolidArea>[
    WorldSolidArea(left: -360, top: -210, width: 120, height: 80),
    WorldSolidArea(left: 180, top: 120, width: 90, height: 150),
    WorldSolidArea(left: -90, top: 240, width: 180, height: 60),
  ],
);
