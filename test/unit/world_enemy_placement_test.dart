import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = WorldDefinitionJsonCodec();

  WorldEnemyPlacement placement({
    String id = 'node',
    String enemyId = 'corrupted_node',
    double x = 0,
    double y = 0,
    double width = 36,
    double height = 36,
    String? displayName,
  }) => WorldEnemyPlacement(
    id: id,
    enemyId: enemyId,
    position: WorldPoint(x: x, y: y),
    hitboxSize: WorldSize(width: width, height: height),
    displayName: displayName,
  );

  Map<String, Object?> baseJson({List<Object?>? enemies}) {
    final json = <String, Object?>{
      'schemaVersion': 1,
      'id': 'enemy-world',
      'bounds': <String, Object?>{'width': 1200, 'height': 900},
      'spawn': <String, Object?>{'x': 0, 'y': 0},
      'solidAreas': <Object?>[],
    };
    if (enemies != null) {
      json['enemies'] = enemies;
    }
    return json;
  }

  Map<String, Object?> enemyJson() => <String, Object?>{
    'id': 'plaza_corrupted_node',
    'enemyId': 'corrupted_node',
    'position': <String, Object?>{'x': 0, 'y': -100},
    'hitboxSize': <String, Object?>{'width': 36, 'height': 36},
    'displayName': 'Corrupted Node',
  };

  void expectFailure({
    required String source,
    required String code,
    required String path,
  }) {
    try {
      codec.decode(source);
      fail('Expected a ContentFailure for: $source');
    } on ContentFailure catch (failure) {
      expect(failure.code, code, reason: 'source: $source');
      expect(failure.message, startsWith('$path:'), reason: failure.message);
    }
  }

  group('WorldEnemyPlacement', () {
    test('trims ids and centres its contact rectangle on the position', () {
      final warning = placement(id: '  node  ', displayName: '  Node  ');

      expect(warning.id, 'node');
      expect(warning.displayName, 'Node');
      expect(warning.hitboxRect.center, const Offset(0, 0));
      expect(warning.hitboxRect.width, 36);
      expect(warning.hitboxRect.height, 36);

      final moved = placement(x: 100, y: -50);
      expect(moved.hitboxRect.left, 82);
      expect(moved.hitboxRect.top, -68);
      expect(moved.hitboxRect.right, 118);
      expect(moved.hitboxRect.bottom, -32);
    });

    test('rejects blank ids, a non-finite position and a bad hitbox', () {
      expect(() => placement(id: '   '), throwsArgumentError);
      expect(() => placement(enemyId: '  '), throwsArgumentError);
      expect(() => placement(displayName: '   '), throwsArgumentError);
      expect(
        () => WorldEnemyPlacement(
          id: 'node',
          enemyId: 'corrupted_node',
          position: const WorldPoint(x: double.nan, y: 0),
          hitboxSize: WorldSize(width: 36, height: 36),
        ),
        throwsArgumentError,
      );
      expect(() => WorldSize(width: 0, height: 36), throwsArgumentError);
      expect(() => WorldSize(width: 36, height: -1), throwsArgumentError);
    });

    test('overlaps solids by area and not by touching edges', () {
      final node = placement(x: 0, y: 0);

      expect(
        node.overlaps(
          WorldSolidArea(left: 10, top: -10, width: 20, height: 20),
        ),
        isTrue,
      );
      expect(
        node.overlaps(
          WorldSolidArea(left: 18, top: -10, width: 20, height: 20),
        ),
        isFalse,
        reason: 'an edge-touching solid shares no area',
      );
      expect(
        node.overlaps(
          WorldSolidArea(left: -200, top: -200, width: 20, height: 20),
        ),
        isFalse,
      );
    });
  });

  group('WorldDefinition invariants', () {
    WorldDefinition definition({
      Iterable<WorldEnemyPlacement> enemies = const <WorldEnemyPlacement>[],
      Iterable<WorldSolidArea> solids = const <WorldSolidArea>[],
    }) => WorldDefinition(
      id: 'enemy-invariants',
      bounds: WorldBounds.centered(width: 400, height: 400),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      solidAreas: solids,
      enemyPlacements: enemies,
    );

    test('accepts a placement and defaults to no enemies', () {
      expect(definition().enemyPlacements, isEmpty);
      expect(
        definition(
          enemies: <WorldEnemyPlacement>[placement()],
        ).enemyPlacements.single.id,
        'node',
      );
    });

    test('rejects duplicate placement ids', () {
      expect(
        () => definition(
          enemies: <WorldEnemyPlacement>[placement(), placement()],
        ),
        throwsArgumentError,
      );
    });

    test('rejects a hitbox that leaves the bounds', () {
      expect(
        () => definition(enemies: <WorldEnemyPlacement>[placement(x: 190)]),
        throwsArgumentError,
        reason: 'right edge 208 is outside the 200 half-width',
      );
      expect(
        () => definition(enemies: <WorldEnemyPlacement>[placement(y: -190)]),
        throwsArgumentError,
      );
    });

    test('rejects a hitbox overlapping a solid area', () {
      expect(
        () => definition(
          enemies: <WorldEnemyPlacement>[placement()],
          solids: <WorldSolidArea>[
            WorldSolidArea(left: 10, top: 10, width: 40, height: 40),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => definition(
          enemies: <WorldEnemyPlacement>[placement()],
          solids: <WorldSolidArea>[
            WorldSolidArea(left: 18, top: 18, width: 40, height: 40),
          ],
        ),
        returnsNormally,
        reason: 'touching edges are allowed',
      );
    });
  });

  group('WorldDefinitionJsonCodec enemies', () {
    test('documents without enemies parse to an empty list', () {
      expect(codec.decode(jsonEncode(baseJson())).enemyPlacements, isEmpty);
    });

    test('parses enemy placements', () {
      final definition = codec.decode(
        jsonEncode(baseJson(enemies: <Object?>[enemyJson()])),
      );

      final parsed = definition.enemyPlacements.single;
      expect(parsed.id, 'plaza_corrupted_node');
      expect(parsed.enemyId, 'corrupted_node');
      expect(parsed.position, const WorldPoint(x: 0, y: -100));
      expect(parsed.hitboxSize, WorldSize(width: 36, height: 36));
      expect(parsed.displayName, 'Corrupted Node');
      expect(parsed.hitboxRect.center, const Offset(0, -100));
    });

    test('displayName is optional', () {
      final enemy = enemyJson()..remove('displayName');

      expect(
        codec
            .decode(jsonEncode(baseJson(enemies: <Object?>[enemy])))
            .enemyPlacements
            .single
            .displayName,
        isNull,
      );
    });

    test('rejects a missing enemyId at its own path', () {
      final enemy = enemyJson()..remove('enemyId');

      expectFailure(
        source: jsonEncode(baseJson(enemies: <Object?>[enemy])),
        code: 'missing_field',
        path: r'$.enemies[0].enemyId',
      );
    });

    test('rejects a non-positive hitbox dimension at its own path', () {
      final enemy = enemyJson();
      (enemy['hitboxSize']! as Map<String, Object?>)['width'] = 0;

      expectFailure(
        source: jsonEncode(baseJson(enemies: <Object?>[enemy])),
        code: 'invalid_value',
        path: r'$.enemies[0].hitboxSize.width',
      );
    });

    test('rejects an unknown enemy field and a blank id', () {
      final unknown = enemyJson()..['color'] = 'violet';
      expectFailure(
        source: jsonEncode(baseJson(enemies: <Object?>[unknown])),
        code: 'unknown_field',
        path: r'$.enemies[0].color',
      );

      final blank = enemyJson()..['id'] = '   ';
      expectFailure(
        source: jsonEncode(baseJson(enemies: <Object?>[blank])),
        code: 'invalid_value',
        path: r'$.enemies[0].id',
      );
    });

    test('rejects unknown keys inside the hitbox', () {
      final enemy = enemyJson();
      (enemy['hitboxSize']! as Map<String, Object?>)['depth'] = 2;

      expectFailure(
        source: jsonEncode(baseJson(enemies: <Object?>[enemy])),
        code: 'unknown_field',
        path: r'$.enemies[0].hitboxSize.depth',
      );
    });

    test(
      'rejects duplicate ids and out-of-bounds hitboxes at the array path',
      () {
        expectFailure(
          source: jsonEncode(
            baseJson(enemies: <Object?>[enemyJson(), enemyJson()]),
          ),
          code: 'invalid_value',
          path: r'$.enemies',
        );

        final far = enemyJson();
        (far['position']! as Map<String, Object?>)['y'] = 10000;
        expectFailure(
          source: jsonEncode(baseJson(enemies: <Object?>[far])),
          code: 'invalid_value',
          path: r'$.enemies',
        );
      },
    );

    test('rejects a hitbox inside a solid area at the array path', () {
      final json = baseJson(enemies: <Object?>[enemyJson()])
        ..['solidAreas'] = <Object?>[
          <String, Object?>{
            'left': -10,
            'top': -110,
            'width': 40,
            'height': 40,
          },
        ];

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.enemies',
      );
    });
  });
}
