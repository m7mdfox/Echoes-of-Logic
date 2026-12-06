import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = WorldDefinitionJsonCodec();

  Map<String, Object?> baseJson({List<Object?>? npcs}) {
    final json = <String, Object?>{
      'schemaVersion': 1,
      'id': 'npc-world',
      'bounds': <String, Object?>{'width': 1200, 'height': 900},
      'spawn': <String, Object?>{'x': 0, 'y': 0},
      'solidAreas': <Object?>[],
    };
    if (npcs != null) {
      json['npcs'] = npcs;
    }
    return json;
  }

  Map<String, Object?> npcJson() => <String, Object?>{
    'id': 'aster',
    'characterId': 'aster',
    'position': <String, Object?>{'x': -150, 'y': -52},
    'facing': 'down',
    'displayHeight': 64,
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

  test('documents without npcs parse to an empty list', () {
    final definition = codec.decode(jsonEncode(baseJson()));

    expect(definition.npcPlacements, isEmpty);
  });

  test('parses NPC placements', () {
    final definition = codec.decode(
      jsonEncode(baseJson(npcs: <Object?>[npcJson()])),
    );

    final placement = definition.npcPlacements.single;
    expect(placement.id, 'aster');
    expect(placement.characterId, 'aster');
    expect(placement.position, const WorldPoint(x: -150, y: -52));
    expect(placement.facing, WorldNpcFacing.down);
    expect(placement.displayHeight, 64);
  });

  test('rejects duplicate placement ids at the npcs path', () {
    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[npcJson(), npcJson()])),
      code: 'invalid_value',
      path: r'$.npcs',
    );
  });

  test('rejects a placement outside the world bounds', () {
    final npc = npcJson();
    (npc['position']! as Map<String, Object?>)['x'] = 10000;

    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[npc])),
      code: 'invalid_value',
      path: r'$.npcs',
    );
  });

  test('rejects missing NPC fields', () {
    final npc = npcJson()..remove('characterId');

    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[npc])),
      code: 'missing_field',
      path: r'$.npcs[0].characterId',
    );
  });

  test('rejects an invalid facing', () {
    final npc = npcJson()..['facing'] = 'sideways';

    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[npc])),
      code: 'invalid_value',
      path: r'$.npcs[0].facing',
    );
  });

  test('rejects a non-positive display height', () {
    final npc = npcJson()..['displayHeight'] = 0;

    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[npc])),
      code: 'invalid_value',
      path: r'$.npcs[0].displayHeight',
    );
  });

  test('rejects blank ids and unknown keys', () {
    final blank = npcJson()..['characterId'] = '   ';
    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[blank])),
      code: 'invalid_value',
      path: r'$.npcs[0].characterId',
    );

    final unknown = npcJson()..['color'] = 'red';
    expectFailure(
      source: jsonEncode(baseJson(npcs: <Object?>[unknown])),
      code: 'unknown_field',
      path: r'$.npcs[0].color',
    );
  });

  test('WorldDefinition rejects duplicate placement ids directly', () {
    WorldNpcPlacement placement(String id) => WorldNpcPlacement(
      id: id,
      characterId: 'aster',
      position: const WorldPoint(x: 0, y: 0),
      facing: WorldNpcFacing.down,
      displayHeight: 64,
    );

    expect(
      () => WorldDefinition(
        id: 'duplicate-npc-world',
        bounds: WorldBounds.centered(width: 200, height: 200),
        spawnPoint: const WorldPoint(x: 0, y: 0),
        npcPlacements: <WorldNpcPlacement>[
          placement('same'),
          placement('same'),
        ],
      ),
      throwsArgumentError,
    );
  });
}
