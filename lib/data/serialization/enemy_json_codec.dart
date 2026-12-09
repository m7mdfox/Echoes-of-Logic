import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_act_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/enemy_definition.dart';

/// Decodes one schema version 1 enemy JSON document.
final class EnemyJsonCodec {
  const EnemyJsonCodec();

  static const int supportedSchemaVersion = 1;
  static const List<String> _fields = <String>[
    'schemaVersion',
    'id',
    'name',
    'maxHp',
    'spareThreshold',
    'mercyGain',
    'baseAttackDamage',
    'attackPatterns',
    'acts',
  ];
  static const List<String> _patternFields = <String>[
    'id',
    'durationSeconds',
    'boxWidth',
    'boxHeight',
    'projectileDamage',
    'invulnerabilitySeconds',
    'projectiles',
  ];
  static const List<String> _projectileFields = <String>[
    'spawnTimeSeconds',
    'startX',
    'startY',
    'velocityX',
    'velocityY',
    'radius',
  ];
  static const List<String> _actFields = <String>[
    'id',
    'label',
    'logLine',
    'mercyGain',
  ];

  EnemyDefinition decode(String source) {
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

    final patterns = <AttackPatternDefinition>[];
    final patternValues = readJsonList(
      root,
      'attackPatterns',
      jsonDocumentRoot,
    );
    for (var index = 0; index < patternValues.length; index++) {
      patterns.add(
        _decodePattern(
          patternValues[index],
          '${jsonChildPath(jsonDocumentRoot, 'attackPatterns')}[$index]',
        ),
      );
    }

    final acts = <CombatActDefinition>[];
    final actValues = readJsonList(root, 'acts', jsonDocumentRoot);
    for (var index = 0; index < actValues.length; index++) {
      final path = '${jsonChildPath(jsonDocumentRoot, 'acts')}[$index]';
      final act = readJsonObject(actValues[index], path);
      rejectUnknownJsonFields(act, _actFields, path);
      try {
        acts.add(
          CombatActDefinition(
            id: readJsonString(act, 'id', path),
            label: readJsonString(act, 'label', path),
            logLine: readJsonString(act, 'logLine', path),
            mercyGain: readJsonInteger(act, 'mercyGain', path),
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(path, error);
      }
    }

    try {
      return EnemyDefinition(
        id: readJsonString(root, 'id', jsonDocumentRoot),
        name: readJsonString(root, 'name', jsonDocumentRoot),
        maxHp: readJsonInteger(root, 'maxHp', jsonDocumentRoot),
        spareThreshold: readJsonInteger(
          root,
          'spareThreshold',
          jsonDocumentRoot,
        ),
        mercyGain: readJsonInteger(root, 'mercyGain', jsonDocumentRoot),
        baseAttackDamage: readJsonInteger(
          root,
          'baseAttackDamage',
          jsonDocumentRoot,
        ),
        attackPatterns: patterns,
        acts: acts,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(jsonDocumentRoot, error);
    }
  }

  AttackPatternDefinition _decodePattern(Object? value, String path) {
    final pattern = readJsonObject(value, path);
    rejectUnknownJsonFields(pattern, _patternFields, path);
    final projectiles = <DodgeProjectileSpawn>[];
    final projectileValues = readJsonList(pattern, 'projectiles', path);
    for (var index = 0; index < projectileValues.length; index++) {
      final projectilePath = '${jsonChildPath(path, 'projectiles')}[$index]';
      final projectile = readJsonObject(
        projectileValues[index],
        projectilePath,
      );
      rejectUnknownJsonFields(projectile, _projectileFields, projectilePath);
      try {
        projectiles.add(
          DodgeProjectileSpawn(
            spawnTimeSeconds: readJsonNumber(
              projectile,
              'spawnTimeSeconds',
              projectilePath,
            ),
            startX: readJsonNumber(projectile, 'startX', projectilePath),
            startY: readJsonNumber(projectile, 'startY', projectilePath),
            velocityX: readJsonNumber(projectile, 'velocityX', projectilePath),
            velocityY: readJsonNumber(projectile, 'velocityY', projectilePath),
            radius: readJsonNumber(projectile, 'radius', projectilePath),
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(projectilePath, error);
      }
    }
    try {
      return AttackPatternDefinition(
        id: readJsonString(pattern, 'id', path),
        durationSeconds: readJsonNumber(pattern, 'durationSeconds', path),
        boxWidth: readJsonNumber(pattern, 'boxWidth', path),
        boxHeight: readJsonNumber(pattern, 'boxHeight', path),
        projectileDamage: readJsonInteger(pattern, 'projectileDamage', path),
        invulnerabilitySeconds: readJsonNumber(
          pattern,
          'invulnerabilitySeconds',
          path,
        ),
        projectiles: projectiles,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(path, error);
    }
  }
}
