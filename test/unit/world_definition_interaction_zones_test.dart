import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = WorldDefinitionJsonCodec();

  Map<String, Object?> baseJson({List<Object?>? interactionZones}) {
    final json = <String, Object?>{
      'schemaVersion': 1,
      'id': 'test-world',
      'bounds': <String, Object?>{'width': 1200, 'height': 900},
      'spawn': <String, Object?>{'x': 0, 'y': 0},
      'solidAreas': <Object?>[],
    };
    if (interactionZones != null) {
      json['interactionZones'] = interactionZones;
    }
    return json;
  }

  Map<String, Object?> zoneJson() => <String, Object?>{
    'id': 'welcome_sign',
    'bounds': <String, Object?>{
      'left': 10,
      'top': -20,
      'width': 100,
      'height': 60,
    },
    'dialogueId': 'welcome_dialogue',
    'promptLabel': 'Read sign',
  };

  Map<String, Object?> doorZoneJson() => <String, Object?>{
    'id': 'bakery_door',
    'bounds': <String, Object?>{
      'left': -395,
      'top': -166,
      'width': 52,
      'height': 36,
    },
    'promptLabel': 'Enter',
    'targetRegionId': 'pathmere_bakery',
    'targetEntryPoint': <String, Object?>{'x': 0, 'y': 60},
    'targetFacing': 'up',
  };

  Map<String, Object?> puzzleZoneJson() => <String, Object?>{
    'id': 'navigation_station_console',
    'bounds': <String, Object?>{
      'left': -56,
      'top': -150,
      'width': 34,
      'height': 28,
    },
    'puzzleId': 'pathmere_navigation_station',
    'promptLabel': 'Repair',
  };

  ContentFailure decodeFailure(String source) {
    try {
      codec.decode(source);
    } on ContentFailure catch (failure) {
      return failure;
    }
    fail('Expected a ContentFailure for: $source');
  }

  void expectFailure({
    required String source,
    required String code,
    required String path,
  }) {
    final failure = decodeFailure(source);
    expect(failure.code, code, reason: 'source: $source');
    expect(failure.message, startsWith('$path:'), reason: failure.message);
  }

  test('documents without interactionZones still parse to an empty list', () {
    final definition = codec.decode(jsonEncode(baseJson()));

    expect(definition.interactionZones, isEmpty);
  });

  test('parses interaction zones with nested bounds', () {
    final definition = codec.decode(
      jsonEncode(baseJson(interactionZones: <Object?>[zoneJson()])),
    );

    final zone = definition.interactionZones.single;
    expect(zone.id, 'welcome_sign');
    expect(zone.dialogueId, 'welcome_dialogue');
    expect(zone.promptLabel, 'Read sign');
    expect(zone.bounds.left, closeTo(10, 1e-9));
    expect(zone.bounds.top, closeTo(-20, 1e-9));
    expect(zone.bounds.right, closeTo(110, 1e-9));
    expect(zone.bounds.bottom, closeTo(40, 1e-9));
  });

  test('reports nested missing and invalid fields', () {
    final missing = baseJson(interactionZones: <Object?>[zoneJson()]);
    final missingZone =
        (missing['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    ((missingZone['bounds'] as Map<String, Object?>)).remove('width');
    expectFailure(
      source: jsonEncode(missing),
      code: 'missing_field',
      path: r'$.interactionZones[0].bounds.width',
    );

    final invalid = baseJson(interactionZones: <Object?>[zoneJson()]);
    final invalidZone =
        (invalid['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    (invalidZone['bounds'] as Map<String, Object?>)['width'] = 0;
    expectFailure(
      source: jsonEncode(invalid),
      code: 'invalid_value',
      path: r'$.interactionZones[0].bounds',
    );

    final blankPrompt = baseJson(interactionZones: <Object?>[zoneJson()]);
    final promptZone =
        (blankPrompt['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    promptZone['promptLabel'] = '   ';
    expectFailure(
      source: jsonEncode(blankPrompt),
      code: 'invalid_value',
      path: r'$.interactionZones[0].promptLabel',
    );
  });

  test('parses scene zones with an entry point and arrival facing', () {
    final definition = codec.decode(
      jsonEncode(baseJson(interactionZones: <Object?>[doorZoneJson()])),
    );

    final zone = definition.interactionZones.single;
    expect(zone.id, 'bakery_door');
    expect(zone.dialogueId, isNull);
    expect(zone.isSceneTransition, isTrue);
    expect(zone.targetRegionId, 'pathmere_bakery');
    expect(zone.targetEntryPoint, const WorldPoint(x: 0, y: 60));
    expect(zone.facing, WorldNpcFacing.up);
    expect(zone.promptLabel, 'Enter');
    expect(zone.bounds.width, closeTo(52, 1e-9));
  });

  test('defaults a scene zone arrival facing to down', () {
    final json = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone.remove('targetFacing');

    final definition = codec.decode(jsonEncode(json));
    expect(definition.interactionZones.single.facing, WorldNpcFacing.down);
  });

  test('rejects a zone that declares both destinations', () {
    final json = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone['dialogueId'] = 'welcome_dialogue';

    expectFailure(
      source: jsonEncode(json),
      code: 'ambiguous_zone_target',
      path: r'$.interactionZones[0]',
    );
  });

  test('rejects a zone that declares no destination', () {
    final json = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone.remove('targetRegionId');
    zone.remove('targetEntryPoint');
    zone.remove('targetFacing');

    expectFailure(
      source: jsonEncode(json),
      code: 'missing_zone_target',
      path: r'$.interactionZones[0]',
    );
  });

  test('reports a scene zone whose region is missing', () {
    final json = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone.remove('targetRegionId');

    expectFailure(
      source: jsonEncode(json),
      code: 'missing_field',
      path: r'$.interactionZones[0].targetRegionId',
    );
  });

  test('rejects an invalid arrival facing', () {
    final json = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone['targetFacing'] = 'north';

    expectFailure(
      source: jsonEncode(json),
      code: 'invalid_value',
      path: r'$.interactionZones[0].targetFacing',
    );
  });

  test('rejects an incomplete entry point or blank target region', () {
    final missing = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final missingZone =
        (missing['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    (missingZone['targetEntryPoint'] as Map<String, Object?>).remove('y');
    expectFailure(
      source: jsonEncode(missing),
      code: 'missing_field',
      path: r'$.interactionZones[0].targetEntryPoint.y',
    );

    final blank = baseJson(interactionZones: <Object?>[doorZoneJson()]);
    final blankZone =
        (blank['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    blankZone['targetRegionId'] = '   ';
    expectFailure(
      source: jsonEncode(blank),
      code: 'invalid_value',
      path: r'$.interactionZones[0].targetRegionId',
    );
  });

  test('rejects unknown zone fields', () {
    final json = baseJson(interactionZones: <Object?>[zoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone['color'] = 'gold';
    expectFailure(
      source: jsonEncode(json),
      code: 'unknown_field',
      path: r'$.interactionZones[0].color',
    );
  });

  test('rejects duplicate interaction-zone ids', () {
    final json = baseJson(interactionZones: <Object?>[zoneJson(), zoneJson()]);
    expectFailure(
      source: jsonEncode(json),
      code: 'invalid_value',
      path: r'$.interactionZones',
    );
  });

  test('parses puzzle zones with a puzzleId destination', () {
    final definition = codec.decode(
      jsonEncode(baseJson(interactionZones: <Object?>[puzzleZoneJson()])),
    );

    final zone = definition.interactionZones.single;
    expect(zone.id, 'navigation_station_console');
    expect(zone.isPuzzle, isTrue);
    expect(zone.puzzleId, 'pathmere_navigation_station');
    expect(zone.promptLabel, 'Repair');
    expect(zone.dialogueId, isNull);
    expect(zone.targetRegionId, isNull);
    expect(zone.isSceneTransition, isFalse);
    expect(zone.isPickup, isFalse);
  });

  test('WorldInteractionZone.puzzle validates its puzzle id', () {
    final zone = WorldInteractionZone.puzzle(
      id: 'console',
      bounds: WorldBounds.centered(width: 30, height: 20),
      puzzleId: 'pathmere_navigation_station',
      promptLabel: 'Repair',
    );
    expect(zone.isPuzzle, isTrue);
    expect(zone.puzzleId, 'pathmere_navigation_station');
    expect(zone.isPickup, isFalse);
    expect(zone.isSceneTransition, isFalse);

    expect(
      () => WorldInteractionZone.puzzle(
        id: 'console',
        bounds: WorldBounds.centered(width: 30, height: 20),
        puzzleId: '   ',
        promptLabel: 'Repair',
      ),
      throwsArgumentError,
    );
  });

  test('rejects a puzzle zone combined with any other destination', () {
    for (final key in <String>['dialogueId', 'itemId']) {
      final json = baseJson(interactionZones: <Object?>[puzzleZoneJson()]);
      final zone =
          (json['interactionZones']! as List<Object?>)[0]!
              as Map<String, Object?>;
      zone[key] = key == 'itemId' ? 'stamina_cell' : 'welcome_dialogue';
      expectFailure(
        source: jsonEncode(json),
        code: 'ambiguous_zone_target',
        path: r'$.interactionZones[0]',
      );
    }

    final sceneJson = baseJson(interactionZones: <Object?>[puzzleZoneJson()]);
    final sceneZone =
        (sceneJson['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    sceneZone['targetRegionId'] = 'pathmere_bakery';
    sceneZone['targetEntryPoint'] = <String, Object?>{'x': 0, 'y': 60};
    expectFailure(
      source: jsonEncode(sceneJson),
      code: 'ambiguous_zone_target',
      path: r'$.interactionZones[0]',
    );
  });

  test('reports a blank puzzle id with its path', () {
    final json = baseJson(interactionZones: <Object?>[puzzleZoneJson()]);
    final zone =
        (json['interactionZones']! as List<Object?>)[0]!
            as Map<String, Object?>;
    zone['puzzleId'] = '   ';
    expectFailure(
      source: jsonEncode(json),
      code: 'invalid_value',
      path: r'$.interactionZones[0].puzzleId',
    );
  });

  test('WorldDefinition rejects duplicate interaction-zone ids directly', () {
    WorldInteractionZone zone(String id) => WorldInteractionZone(
      id: id,
      bounds: WorldBounds.centered(width: 10, height: 10),
      dialogueId: 'dialogue',
      promptLabel: 'Read',
    );

    expect(
      () => WorldDefinition(
        id: 'duplicate-zone-world',
        bounds: WorldBounds.centered(width: 200, height: 200),
        spawnPoint: const WorldPoint(x: 0, y: 0),
        interactionZones: <WorldInteractionZone>[zone('same'), zone('same')],
      ),
      throwsArgumentError,
    );
  });
}
