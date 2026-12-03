import 'package:echoes_of_logic/features/exploration/domain/player_spawn_validator.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/collision/player_collision_resolver.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/movement/player_movement.dart';
import 'package:echoes_of_logic/game/world/world_geometry.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds the player exactly as [EchoesGame] does: the spawn is converted to
/// the Float32-backed [Vector2] the component stores, and the collision body is
/// read from the component rather than recomputed here.
PlayerComponent createPlayer(
  WorldDefinition definition, {
  Vector2 Function()? readInput,
}) {
  return PlayerComponent(
    movement: const PlayerMovement(),
    readInput: readInput ?? () => Vector2.zero(),
    collisionResolver: PlayerCollisionResolver(
      worldBounds: toGameWorldBounds(definition),
      obstacles: toSolidObstacleRects(definition),
    ),
    position: Vector2(definition.spawnPoint.x, definition.spawnPoint.y),
  );
}

/// Runs the production spawn check against the component's real body geometry.
bool acceptsSpawn(WorldDefinition definition) {
  final body = createPlayer(definition).collisionBody;
  try {
    const PlayerSpawnValidator().validateBody(
      definition: definition,
      left: body.left,
      top: body.top,
      right: body.right,
      bottom: body.bottom,
    );
    return true;
  } on ArgumentError {
    return false;
  }
}

void main() {
  group('Float32 spawn geometry', () {
    test('rejects the reviewed horizontal fractional-edge case', () {
      const spawnX = 171.000008;
      // The double-precision body right edge, which the old validator used.
      final edge = (spawnX - 9.0) + 18.0;
      final definition = WorldDefinition(
        id: 'float32-left-edge',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: spawnX, y: 165),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: edge, top: 120, width: 90, height: 150),
        ],
      );

      // The requested spawn touches the edge exactly in double precision...
      expect(spawnX + 9, closeTo(edge, 1e-12));
      // ...but the stored Float32 position rounds inwards, so the real body
      // penetrates the solid and must be rejected.
      final stored = Vector2(spawnX, 165);
      expect(stored.x, greaterThan(spawnX));
      expect(acceptsSpawn(definition), isFalse);
    });

    test('rejects the reviewed vertical fractional-edge case', () {
      const spawnY = 165.000001;
      const solidBottom = spawnY + 9.0;
      final definition = WorldDefinition(
        id: 'float32-top-edge',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 0, y: spawnY),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(
            left: -100,
            top: solidBottom - 100,
            width: 200,
            height: 100,
          ),
        ],
      );

      // Stored y rounds down to 165.0, moving the body 1e-6 into the solid.
      expect(Vector2(0, spawnY).y, 165.0);
      expect(acceptsSpawn(definition), isFalse);
    });

    test('rejects a fractional edge approached from the right', () {
      const spawnX = 170.99999;
      const edge = spawnX - 9.0;
      final definition = WorldDefinition(
        id: 'float32-right-edge',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: spawnX, y: 165),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: edge - 100, top: 120, width: 100, height: 150),
        ],
      );

      // Stored x rounds down, so the body left edge crosses the solid's right
      // edge even though the requested values touch exactly.
      final stored = Vector2(spawnX, 165);
      expect(stored.x, lessThan(spawnX));
      expect(acceptsSpawn(definition), isFalse);
    });

    test('accepts an exactly touching solid edge', () {
      final definition = WorldDefinition(
        id: 'exact-touch',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 171, y: 165),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: 180, top: 120, width: 90, height: 150),
        ],
      );

      final player = createPlayer(definition);
      expect(player.collisionBody.right, 180);
      expect(acceptsSpawn(definition), isTrue);
    });

    test('accepts an exactly touching world boundary', () {
      final definition = WorldDefinition(
        id: 'exact-boundary',
        bounds: WorldBounds.centered(width: 200, height: 200),
        spawnPoint: const WorldPoint(x: -91, y: 79),
      );

      final player = createPlayer(definition);
      expect(player.collisionBody.left, -100);
      expect(player.collisionBody.bottom, 100);
      expect(acceptsSpawn(definition), isTrue);
    });

    test('rejects a boundary case that only penetrates after conversion', () {
      // At this coordinate scale the Float32 quantum is 6.1e-5, so a spawn in
      // the lower half of the band rounds away from the origin.
      const spawnX = -591.30003;
      const worldLeft = -600.30004;
      final definition = WorldDefinition(
        id: 'float32-boundary',
        bounds: WorldBounds(
          left: worldLeft,
          top: -450,
          right: 600.3,
          bottom: 450,
        ),
        spawnPoint: const WorldPoint(x: spawnX, y: 0),
      );

      // The requested body is just inside the left bound...
      expect(spawnX - 9, greaterThan(worldLeft));
      // ...but the stored position rounds outwards, so the real body lies
      // outside the world and must be rejected.
      final stored = Vector2(spawnX, 0);
      expect(stored.x, lessThan(spawnX));
      expect(acceptsSpawn(definition), isFalse);
    });

    test('builds the body from the stored position plus the body offset', () {
      const spawnY = 165.000001;
      final definition = WorldDefinition(
        id: 'offset-path',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 0, y: spawnY),
      );

      final player = createPlayer(definition);
      expect(player.position.y, 165.0);
      // The 15-unit offset is applied to the stored y, in double precision.
      expect(player.collisionBody.top, 174.0);
      expect(player.collisionBody.bottom, 186.0);
      // The requested double would have produced a body 1e-6 lower.
      expect(spawnY + 15 - 6, greaterThan(player.collisionBody.top));
    });

    test('an accepted spawn cannot pass through an obstacle moving right', () {
      final definition = WorldDefinition(
        id: 'repeated-right',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 170.999996, y: 165),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: 180, top: 120, width: 90, height: 150),
        ],
      );
      expect(acceptsSpawn(definition), isTrue);

      final player = createPlayer(definition, readInput: () => Vector2(1, 0));
      final obstacle = toSolidObstacleRects(definition).single;
      expect(player.collisionBody.overlaps(obstacle), isFalse);

      for (var frame = 0; frame < 20; frame++) {
        player.update(1);
        expect(
          player.collisionBody.right,
          lessThanOrEqualTo(obstacle.left),
          reason: 'frame $frame: ${player.collisionBody}',
        );
        expect(player.collisionBody.overlaps(obstacle), isFalse);
      }
      expect(player.collisionBody.right, greaterThan(179.99));
    });

    test('an accepted spawn cannot pass through an obstacle moving left', () {
      final definition = WorldDefinition(
        id: 'repeated-left',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 189, y: 165),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: 90, top: 120, width: 90, height: 150),
        ],
      );
      expect(acceptsSpawn(definition), isTrue);

      final player = createPlayer(definition, readInput: () => Vector2(-1, 0));
      final obstacle = toSolidObstacleRects(definition).single;
      expect(player.collisionBody.left, 180);
      expect(player.collisionBody.overlaps(obstacle), isFalse);

      for (var frame = 0; frame < 20; frame++) {
        player.update(1);
        expect(
          player.collisionBody.left,
          greaterThanOrEqualTo(obstacle.right),
          reason: 'frame $frame: ${player.collisionBody}',
        );
        expect(player.collisionBody.overlaps(obstacle), isFalse);
      }
      expect(player.collisionBody.left, lessThan(180.01));
    });
  });
}
