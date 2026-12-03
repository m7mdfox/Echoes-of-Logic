import 'package:echoes_of_logic/features/exploration/domain/player_spawn_validator.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = PlayerSpawnValidator();

  // Double-precision mirror of the production body for the domain rule. The
  // Float32 conversion path is covered through the real PlayerComponent in
  // test/unit/player_spawn_geometry_test.dart.
  void validateSpawn(WorldDefinition definition) {
    final spawn = definition.spawnPoint;
    validator.validateBody(
      definition: definition,
      left: spawn.x - 9,
      top: spawn.y + 9,
      right: spawn.x + 9,
      bottom: spawn.y + 21,
    );
  }

  WorldDefinition world({
    WorldBounds? bounds,
    WorldPoint spawn = const WorldPoint(x: 0, y: 0),
    List<WorldSolidArea> solidAreas = const <WorldSolidArea>[],
  }) {
    return WorldDefinition(
      id: 'spawn-test',
      bounds: bounds ?? WorldBounds.centered(width: 200, height: 200),
      spawnPoint: spawn,
      solidAreas: solidAreas,
    );
  }

  test('accepts a spawn whose collision body is clear of everything', () {
    expect(() => validateSpawn(world()), returnsNormally);
  });

  test('accepts a spawn whose collision body sits flush with the bounds', () {
    // Left edge: spawn.x - 9 == -100. Bottom edge: spawn.y + 21 == 100.
    expect(
      () => validateSpawn(world(spawn: const WorldPoint(x: -91, y: 79))),
      returnsNormally,
    );
  });

  test('rejects a collision body that crosses the left or right bound', () {
    expect(
      () => validateSpawn(world(spawn: const WorldPoint(x: -91.5, y: 0))),
      throwsArgumentError,
    );
    expect(
      () => validateSpawn(world(spawn: const WorldPoint(x: 91.5, y: 0))),
      throwsArgumentError,
    );
  });

  test(
    'rejects a collision body outside the bounds while its center is inside',
    () {
      // The spawn point is inside this 200 x 200 world, but the feet body is
      // not.
      expect(
        () => validateSpawn(world(spawn: const WorldPoint(x: 95, y: 0))),
        throwsArgumentError,
      );
      expect(
        () => validateSpawn(world(spawn: const WorldPoint(x: 0, y: 85))),
        throwsArgumentError,
      );
    },
  );

  test('rejects a collision body that overlaps a solid area', () {
    final definition = world(
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: -30, top: -30, width: 60, height: 60),
      ],
    );

    expect(() => validateSpawn(definition), throwsArgumentError);
  });

  test('allows a collision body that only touches a solid edge', () {
    final definition = world(
      spawn: const WorldPoint(x: 60, y: 0),
      solidAreas: <WorldSolidArea>[
        // Body right edge is 60 + 9 = 69, exactly the solid's left edge.
        WorldSolidArea(left: 69, top: -40, width: 20, height: 80),
      ],
    );

    expect(() => validateSpawn(definition), returnsNormally);
  });

  test('accepts a spawn in a gap between solid areas', () {
    final definition = world(
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: -60, top: -60, width: 40, height: 40),
        WorldSolidArea(left: 20, top: 20, width: 40, height: 40),
      ],
    );

    expect(() => validateSpawn(definition), returnsNormally);
  });

  test('rejects a malformed collision body rectangle', () {
    final definition = world();

    expect(
      () => validator.validateBody(
        definition: definition,
        left: 10,
        top: 0,
        right: 10,
        bottom: 10,
      ),
      throwsArgumentError,
    );
    expect(
      () => validator.validateBody(
        definition: definition,
        left: 0,
        top: 10,
        right: 10,
        bottom: 10,
      ),
      throwsArgumentError,
    );
    expect(
      () => validator.validateBody(
        definition: definition,
        left: 0,
        top: 0,
        right: double.infinity,
        bottom: 10,
      ),
      throwsArgumentError,
    );
  });
}
