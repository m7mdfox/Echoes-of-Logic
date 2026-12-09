import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/status_effect.dart';

/// Decodes one schema version 1 ability JSON document.
final class AbilityJsonCodec {
  const AbilityJsonCodec();

  static const int supportedSchemaVersion = 1;
  static const List<String> _fields = <String>[
    'schemaVersion',
    'id',
    'name',
    'staminaCost',
    'baseDamage',
    'description',
    'inflictStatusEffectId',
    'inflictDurationTurns',
  ];

  CombatSkillDefinition decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        '$jsonDocumentRoot: malformed JSON: ${error.message}',
        code: 'malformed_json',
      );
    }

    final root = readJsonObject(decoded, jsonDocumentRoot);
    rejectUnknownJsonFields(root, _fields, jsonDocumentRoot);
    requireJsonSchemaVersion(root, supported: supportedSchemaVersion);

    final statusId = root.containsKey('inflictStatusEffectId')
        ? readJsonString(root, 'inflictStatusEffectId', jsonDocumentRoot)
        : null;
    final duration = root.containsKey('inflictDurationTurns')
        ? readJsonInteger(root, 'inflictDurationTurns', jsonDocumentRoot)
        : null;
    if (statusId != null && StatusEffectRegistry.byId(statusId) == null) {
      throw ContentFailure(
        '${jsonChildPath(jsonDocumentRoot, 'inflictStatusEffectId')}: '
        'unknown status effect "$statusId"',
        code: 'invalid_value',
      );
    }
    if (statusId == null && duration != null) {
      throw const ContentFailure(
        r'$.inflictDurationTurns: requires inflictStatusEffectId',
        code: 'missing_field',
      );
    }

    try {
      return CombatSkillDefinition(
        id: readJsonString(root, 'id', jsonDocumentRoot),
        name: readJsonString(root, 'name', jsonDocumentRoot),
        description: readJsonString(root, 'description', jsonDocumentRoot),
        staminaCost: readJsonInteger(root, 'staminaCost', jsonDocumentRoot),
        damage: readJsonInteger(root, 'baseDamage', jsonDocumentRoot),
        inflictStatusEffectId: statusId,
        inflictDurationTurns: duration,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(jsonDocumentRoot, error);
    }
  }
}
