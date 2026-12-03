import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldDefinition definitionWith({
    WorldBounds? bounds,
    WorldPoint? spawnPoint,
    List<WorldSolidArea> solidAreas = const <WorldSolidArea>[],
  }) {
    return WorldDefinition(
      id: 'test-world',
      bounds: bounds ?? WorldBounds.centered(width: 200, height: 200),
      spawnPoint: spawnPoint ?? const WorldPoint(x: 0, y: 0),
      solidAreas: solidAreas,
    );
  }

  group('WorldDefinition construction', () {
    test('accepts a valid definition and exposes its geometry', () {
      final definition = definitionWith(
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: -20, top: -20, width: 40, height: 40),
        ],
      );

      expect(definition.id, 'test-world');
      expect(definition.bounds.left, closeTo(-100, 1e-9));
      expect(definition.bounds.top, closeTo(-100, 1e-9));
      expect(definition.bounds.width, closeTo(200, 1e-9));
      expect(definition.bounds.height, closeTo(200, 1e-9));
      expect(definition.bounds.center, const WorldPoint(x: 0, y: 0));
      expect(definition.spawnPoint, const WorldPoint(x: 0, y: 0));
      expect(definition.solidAreas, hasLength(1));

      final area = definition.solidAreas.single;
      expect(area.left, closeTo(-20, 1e-9));
      expect(area.top, closeTo(-20, 1e-9));
      expect(area.right, closeTo(20, 1e-9));
      expect(area.bottom, closeTo(20, 1e-9));
    });

    test('accepts a spawn point on the world edge', () {
      expect(
        () => definitionWith(spawnPoint: const WorldPoint(x: 100, y: -100)),
        returnsNormally,
      );
    });

    test('exposes an unmodifiable solid-area collection', () {
      final definition = definitionWith(
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: 0, top: 0, width: 10, height: 10),
        ],
      );

      expect(
        () => definition.solidAreas.add(
          WorldSolidArea(left: 40, top: 40, width: 10, height: 10),
        ),
        throwsUnsupportedError,
      );
    });

    test('allows overlapping but distinct solid areas', () {
      final first = WorldSolidArea(left: 0, top: 0, width: 40, height: 40);
      final second = WorldSolidArea(left: 20, top: 20, width: 40, height: 40);

      expect(
        () => definitionWith(solidAreas: <WorldSolidArea>[first, second]),
        returnsNormally,
      );
    });

    test('rejects an empty world identity', () {
      expect(
        () => WorldDefinition(
          id: '   ',
          bounds: WorldBounds.centered(width: 200, height: 200),
          spawnPoint: const WorldPoint(x: 0, y: 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a spawn point outside the world bounds', () {
      expect(
        () => definitionWith(spawnPoint: const WorldPoint(x: 100.5, y: 0)),
        throwsArgumentError,
      );
      expect(
        () => definitionWith(spawnPoint: const WorldPoint(x: 0, y: -100.5)),
        throwsArgumentError,
      );
    });

    test('rejects a non-finite spawn point', () {
      expect(
        () => definitionWith(spawnPoint: const WorldPoint(x: 0, y: double.nan)),
        throwsArgumentError,
      );
      expect(
        () => definitionWith(
          spawnPoint: const WorldPoint(x: double.infinity, y: 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects exact duplicate solid areas', () {
      expect(
        () => definitionWith(
          solidAreas: <WorldSolidArea>[
            WorldSolidArea(left: 10, top: 10, width: 30, height: 30),
            WorldSolidArea(left: 10, top: 10, width: 30, height: 30),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('WorldBounds validation', () {
    test('rejects non-finite edges', () {
      expect(
        () => WorldBounds(left: 0, top: 0, right: double.infinity, bottom: 10),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds(left: double.nan, top: 0, right: 10, bottom: 10),
        throwsArgumentError,
      );
    });

    test('rejects non-positive dimensions', () {
      expect(
        () => WorldBounds.centered(width: 0, height: 100),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds.centered(width: 100, height: -1),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds.centered(width: 100, height: double.infinity),
        throwsArgumentError,
      );
    });

    test('rejects inverted edges', () {
      expect(
        () => WorldBounds(left: 10, top: 0, right: 0, bottom: 10),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds(left: 0, top: 10, right: 10, bottom: 0),
        throwsArgumentError,
      );
    });
  });

  group('WorldSolidArea validation', () {
    test('rejects non-positive dimensions', () {
      expect(
        () => WorldSolidArea(left: 0, top: 0, width: 0, height: 10),
        throwsArgumentError,
      );
      expect(
        () => WorldSolidArea(left: 0, top: 0, width: 10, height: 0),
        throwsArgumentError,
      );
      expect(
        () => WorldSolidArea(left: 0, top: 0, width: 10, height: -5),
        throwsArgumentError,
      );
    });

    test('rejects non-finite values', () {
      expect(
        () => WorldSolidArea(left: double.nan, top: 0, width: 10, height: 10),
        throwsArgumentError,
      );
      expect(
        () =>
            WorldSolidArea(left: 0, top: 0, width: double.infinity, height: 10),
        throwsArgumentError,
      );
    });
  });

  group('development world fixture', () {
    test('preserves the Phase 2C temporary world configuration', () {
      final definition = createDevelopmentWorldDefinition();

      expect(definition.id, developmentWorldId);
      expect(definition.bounds.left, closeTo(-600, 1e-9));
      expect(definition.bounds.top, closeTo(-450, 1e-9));
      expect(definition.bounds.right, closeTo(600, 1e-9));
      expect(definition.bounds.bottom, closeTo(450, 1e-9));
      expect(definition.bounds.width, closeTo(1200, 1e-9));
      expect(definition.bounds.height, closeTo(900, 1e-9));
      expect(definition.spawnPoint, const WorldPoint(x: 0, y: 0));

      expect(definition.solidAreas, hasLength(3));
      final first = definition.solidAreas[0];
      expect(first.left, closeTo(-360, 1e-9));
      expect(first.top, closeTo(-210, 1e-9));
      expect(first.width, closeTo(120, 1e-9));
      expect(first.height, closeTo(80, 1e-9));

      final second = definition.solidAreas[1];
      expect(second.left, closeTo(180, 1e-9));
      expect(second.top, closeTo(120, 1e-9));
      expect(second.width, closeTo(90, 1e-9));
      expect(second.height, closeTo(150, 1e-9));

      final third = definition.solidAreas[2];
      expect(third.left, closeTo(-90, 1e-9));
      expect(third.top, closeTo(240, 1e-9));
      expect(third.width, closeTo(180, 1e-9));
      expect(third.height, closeTo(60, 1e-9));
    });
  });
}
