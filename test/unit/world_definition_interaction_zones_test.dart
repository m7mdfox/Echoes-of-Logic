import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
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
