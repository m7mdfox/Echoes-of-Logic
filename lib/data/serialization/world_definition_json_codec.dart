import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';

/// Decodes schema version 1 world definition JSON into a [WorldDefinition].
///
/// The codec validates only the JSON shape: required fields, value types,
/// finite numbers, supported schema version and unknown fields. Semantic rules
/// (positive extents, spawn inside bounds, duplicate solids) are enforced by
/// the domain constructors, which this codec reuses rather than duplicating.
///
/// Every rejection is a [ContentFailure] whose message starts with the JSON
/// path of the offending value, for example `$.solidAreas[1].width`.
final class WorldDefinitionJsonCodec {
  const WorldDefinitionJsonCodec();

  /// The only schema version this codec understands.
  static const int supportedSchemaVersion = 1;

  static const List<String> _rootFields = <String>[
    'schemaVersion',
    'id',
    'bounds',
    'spawn',
    'solidAreas',
    'interactionZones',
    'npcs',
    'enemies',
    'backgroundImageAsset',
    'displayName',
    'objectiveLabel',
  ];
  static const List<String> _boundsFields = <String>['width', 'height'];
  static const List<String> _spawnFields = <String>['x', 'y'];
  static const List<String> _solidFields = <String>[
    'left',
    'top',
    'width',
    'height',
  ];
  static const List<String> _interactionZoneFields = <String>[
    'id',
    'bounds',
    'dialogueId',
    'promptLabel',
    'targetRegionId',
    'targetEntryPoint',
    'targetFacing',
    'itemId',
    'puzzleId',
  ];
  static const List<String> _zoneEntryPointFields = <String>['x', 'y'];
  static const List<String> _interactionBoundsFields = <String>[
    'left',
    'top',
    'width',
    'height',
  ];
  static const List<String> _npcFields = <String>[
    'id',
    'characterId',
    'position',
    'facing',
    'displayHeight',
  ];
  static const List<String> _npcPositionFields = <String>['x', 'y'];
  static const List<String> _enemyFields = <String>[
    'id',
    'enemyId',
    'position',
    'hitboxSize',
    'displayName',
  ];
  static const List<String> _enemyHitboxFields = <String>['width', 'height'];

  /// Decodes [source] into a validated [WorldDefinition].
  WorldDefinition decode(String source) {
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
    rejectUnknownJsonFields(root, _rootFields, jsonDocumentRoot);
    requireJsonSchemaVersion(root, supported: supportedSchemaVersion);

    final id = readJsonString(root, 'id', jsonDocumentRoot);
    final bounds = _decodeBounds(
      readJsonObjectField(root, 'bounds', jsonDocumentRoot),
    );
    final spawnPoint = _decodeSpawn(
      readJsonObjectField(root, 'spawn', jsonDocumentRoot),
    );
    final solidAreas = _decodeSolids(
      readJsonList(root, 'solidAreas', jsonDocumentRoot),
    );
    final interactionZones = root.containsKey('interactionZones')
        ? _decodeInteractionZones(
            readJsonList(root, 'interactionZones', jsonDocumentRoot),
          )
        : const <WorldInteractionZone>[];
    final npcPlacements = root.containsKey('npcs')
        ? _decodeNpcPlacements(readJsonList(root, 'npcs', jsonDocumentRoot))
        : const <WorldNpcPlacement>[];
    final enemyPlacements = root.containsKey('enemies')
        ? _decodeEnemyPlacements(
            readJsonList(root, 'enemies', jsonDocumentRoot),
          )
        : const <WorldEnemyPlacement>[];
    final backgroundImageAsset = root.containsKey('backgroundImageAsset')
        ? readJsonString(root, 'backgroundImageAsset', jsonDocumentRoot)
        : null;
    final displayName = _decodeOptionalLabel(root, 'displayName');
    final objectiveLabel = _decodeOptionalLabel(root, 'objectiveLabel');

    return _buildDefinition(
      id: id,
      bounds: bounds,
      spawnPoint: spawnPoint,
      solidAreas: solidAreas,
      interactionZones: interactionZones,
      npcPlacements: npcPlacements,
      enemyPlacements: enemyPlacements,
      backgroundImageAsset: backgroundImageAsset,
      displayName: displayName,
      objectiveLabel: objectiveLabel,
    );
  }

  /// Reads an optional player-facing label, `null` when the field is omitted.
  ///
  /// Present labels are trimmed, and a blank one is rejected rather than
  /// rendered as an empty HUD pill.
  String? _decodeOptionalLabel(Map<String, Object?> root, String key) {
    if (!root.containsKey(key)) {
      return null;
    }
    final path = jsonChildPath(jsonDocumentRoot, key);
    final label = readJsonString(root, key, jsonDocumentRoot).trim();
    if (label.isEmpty) {
      throw ContentFailure(
        '$path: expected a non-empty string',
        code: 'invalid_value',
      );
    }
    return label;
  }

  WorldBounds _decodeBounds(Map<String, Object?> map) {
    const path = r'$.bounds';
    rejectUnknownJsonFields(map, _boundsFields, path);
    final width = readJsonNumber(map, 'width', path);
    final height = readJsonNumber(map, 'height', path);
    try {
      return WorldBounds.centered(width: width, height: height);
    } on ArgumentError catch (error) {
      throw invalidJsonValue(path, error);
    }
  }

  WorldPoint _decodeSpawn(Map<String, Object?> map) {
    const path = r'$.spawn';
    rejectUnknownJsonFields(map, _spawnFields, path);
    return WorldPoint(
      x: readJsonNumber(map, 'x', path),
      y: readJsonNumber(map, 'y', path),
    );
  }

  List<WorldSolidArea> _decodeSolids(List<Object?> values) {
    const path = r'$.solidAreas';
    final solidAreas = <WorldSolidArea>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _solidFields, itemPath);
      final left = readJsonNumber(map, 'left', itemPath);
      final top = readJsonNumber(map, 'top', itemPath);
      final width = readJsonNumber(map, 'width', itemPath);
      final height = readJsonNumber(map, 'height', itemPath);
      try {
        solidAreas.add(
          WorldSolidArea(left: left, top: top, width: width, height: height),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(itemPath, error);
      }
    }
    return solidAreas;
  }

  List<WorldInteractionZone> _decodeInteractionZones(List<Object?> values) {
    const path = r'$.interactionZones';
    final zones = <WorldInteractionZone>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _interactionZoneFields, itemPath);
      final id = readJsonString(map, 'id', itemPath);
      final bounds = _decodeInteractionBounds(
        readJsonObjectField(map, 'bounds', itemPath),
        '$itemPath.bounds',
      );
      final promptLabel = readJsonString(map, 'promptLabel', itemPath);

      // A zone has exactly one destination: the fields of the other kind are
      // rejected, so half-authored zones cannot silently do the wrong thing.
      final hasDialogue = map.containsKey('dialogueId');
      final hasTarget =
          map.containsKey('targetRegionId') ||
          map.containsKey('targetEntryPoint') ||
          map.containsKey('targetFacing');
      final hasPickup = map.containsKey('itemId');
      final hasPuzzle = map.containsKey('puzzleId');
      final destinationCount = [
        hasDialogue,
        hasTarget,
        hasPickup,
        hasPuzzle,
      ].where((value) => value).length;
      if (destinationCount != 1) {
        throw ContentFailure(
          destinationCount == 0
              ? '$itemPath: must declare either "dialogueId", '
                    '"targetRegionId", "itemId" or "puzzleId"'
              : '$itemPath: must declare exactly one of "dialogueId", '
                    '"targetRegionId", "itemId" or "puzzleId"',
          code: destinationCount == 0
              ? 'missing_zone_target'
              : 'ambiguous_zone_target',
        );
      }

      try {
        if (hasPuzzle) {
          zones.add(
            WorldInteractionZone.puzzle(
              id: id,
              bounds: bounds,
              puzzleId: readJsonString(map, 'puzzleId', itemPath),
              promptLabel: promptLabel,
            ),
          );
          continue;
        }
        if (hasPickup) {
          zones.add(
            WorldInteractionZone.pickup(
              id: id,
              bounds: bounds,
              itemId: readJsonString(map, 'itemId', itemPath),
              promptLabel: promptLabel,
            ),
          );
          continue;
        }
        if (hasDialogue) {
          zones.add(
            WorldInteractionZone(
              id: id,
              bounds: bounds,
              dialogueId: readJsonString(map, 'dialogueId', itemPath),
              promptLabel: promptLabel,
            ),
          );
          continue;
        }

        final targetRegionId = readJsonString(map, 'targetRegionId', itemPath);
        final entryPath = jsonChildPath(itemPath, 'targetEntryPoint');
        final entryMap = readJsonObjectField(map, 'targetEntryPoint', itemPath);
        rejectUnknownJsonFields(entryMap, _zoneEntryPointFields, entryPath);
        final entryPoint = WorldPoint(
          x: readJsonNumber(entryMap, 'x', entryPath),
          y: readJsonNumber(entryMap, 'y', entryPath),
        );
        zones.add(
          WorldInteractionZone.scene(
            id: id,
            bounds: bounds,
            targetRegionId: targetRegionId,
            targetEntryPoint: entryPoint,
            promptLabel: promptLabel,
            facing: _decodeZoneFacing(map, itemPath),
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(_interactionZonePath(itemPath, error), error);
      }
    }
    return zones;
  }

  /// Reads the optional arrival facing of a scene zone, defaulting to `down`.
  WorldNpcFacing _decodeZoneFacing(Map<String, Object?> map, String itemPath) {
    if (!map.containsKey('targetFacing')) {
      return WorldNpcFacing.down;
    }
    final facingPath = jsonChildPath(itemPath, 'targetFacing');
    final facingText = readJsonString(map, 'targetFacing', itemPath).trim();
    for (final facing in WorldNpcFacing.values) {
      if (facing.name == facingText) {
        return facing;
      }
    }
    throw ContentFailure(
      '$facingPath: expected one of '
      '${WorldNpcFacing.values.map((facing) => facing.name).join(', ')}',
      code: 'invalid_value',
    );
  }

  List<WorldNpcPlacement> _decodeNpcPlacements(List<Object?> values) {
    const path = r'$.npcs';
    final placements = <WorldNpcPlacement>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _npcFields, itemPath);

      final id = readJsonString(map, 'id', itemPath);
      final characterId = readJsonString(map, 'characterId', itemPath);

      final positionPath = jsonChildPath(itemPath, 'position');
      final positionMap = readJsonObjectField(map, 'position', itemPath);
      rejectUnknownJsonFields(positionMap, _npcPositionFields, positionPath);
      final position = WorldPoint(
        x: readJsonNumber(positionMap, 'x', positionPath),
        y: readJsonNumber(positionMap, 'y', positionPath),
      );

      final facingText = readJsonString(map, 'facing', itemPath);
      final WorldNpcFacing facing;
      try {
        facing = WorldNpcFacing.values.byName(facingText);
      } on ArgumentError catch (error) {
        throw invalidJsonValue('$itemPath.facing', error);
      }

      final displayHeight = readJsonNumber(map, 'displayHeight', itemPath);
      try {
        placements.add(
          WorldNpcPlacement(
            id: id,
            characterId: characterId,
            position: position,
            facing: facing,
            displayHeight: displayHeight,
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(_npcPath(itemPath, error), error);
      }
    }
    return placements;
  }

  List<WorldEnemyPlacement> _decodeEnemyPlacements(List<Object?> values) {
    const path = r'$.enemies';
    final placements = <WorldEnemyPlacement>[];
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$path[$index]';
      final map = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(map, _enemyFields, itemPath);

      final id = readJsonString(map, 'id', itemPath);
      final enemyId = readJsonString(map, 'enemyId', itemPath);

      final positionPath = jsonChildPath(itemPath, 'position');
      final positionMap = readJsonObjectField(map, 'position', itemPath);
      rejectUnknownJsonFields(positionMap, _npcPositionFields, positionPath);
      final position = WorldPoint(
        x: readJsonNumber(positionMap, 'x', positionPath),
        y: readJsonNumber(positionMap, 'y', positionPath),
      );

      final hitboxPath = jsonChildPath(itemPath, 'hitboxSize');
      final hitboxMap = readJsonObjectField(map, 'hitboxSize', itemPath);
      rejectUnknownJsonFields(hitboxMap, _enemyHitboxFields, hitboxPath);
      final WorldSize hitboxSize;
      try {
        hitboxSize = WorldSize(
          width: readJsonNumber(hitboxMap, 'width', hitboxPath),
          height: readJsonNumber(hitboxMap, 'height', hitboxPath),
        );
      } on ArgumentError catch (error) {
        final dimension = error.name;
        throw invalidJsonValue(
          dimension == null ? hitboxPath : '$hitboxPath.$dimension',
          error,
        );
      }

      String? displayName;
      if (map.containsKey('displayName')) {
        final label = readJsonString(map, 'displayName', itemPath).trim();
        if (label.isEmpty) {
          throw ContentFailure(
            '${jsonChildPath(itemPath, 'displayName')}: '
            'expected a non-empty string',
            code: 'invalid_value',
          );
        }
        displayName = label;
      }

      try {
        placements.add(
          WorldEnemyPlacement(
            id: id,
            enemyId: enemyId,
            position: position,
            hitboxSize: hitboxSize,
            displayName: displayName,
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(_enemyPath(itemPath, error), error);
      }
    }
    return placements;
  }

  WorldBounds _decodeInteractionBounds(Map<String, Object?> map, String path) {
    rejectUnknownJsonFields(map, _interactionBoundsFields, path);
    final left = readJsonNumber(map, 'left', path);
    final top = readJsonNumber(map, 'top', path);
    final width = readJsonNumber(map, 'width', path);
    final height = readJsonNumber(map, 'height', path);
    try {
      return WorldBounds(
        left: left,
        top: top,
        right: left + width,
        bottom: top + height,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(path, error);
    }
  }

  WorldDefinition _buildDefinition({
    required String id,
    required WorldBounds bounds,
    required WorldPoint spawnPoint,
    required List<WorldSolidArea> solidAreas,
    required List<WorldInteractionZone> interactionZones,
    required List<WorldNpcPlacement> npcPlacements,
    required List<WorldEnemyPlacement> enemyPlacements,
    String? backgroundImageAsset,
    String? displayName,
    String? objectiveLabel,
  }) {
    try {
      return WorldDefinition(
        id: id,
        bounds: bounds,
        spawnPoint: spawnPoint,
        solidAreas: solidAreas,
        interactionZones: interactionZones,
        npcPlacements: npcPlacements,
        enemyPlacements: enemyPlacements,
        backgroundImageAsset: backgroundImageAsset,
        displayName: displayName,
        objectiveLabel: objectiveLabel,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(_definitionPath(error), error);
    }
  }

  String _interactionZonePath(String itemPath, ArgumentError error) =>
      switch (error.name) {
        'id' => '$itemPath.id',
        'dialogueId' => '$itemPath.dialogueId',
        'promptLabel' => '$itemPath.promptLabel',
        'targetRegionId' => '$itemPath.targetRegionId',
        'targetEntryPoint' => '$itemPath.targetEntryPoint',
        'itemId' => '$itemPath.itemId',
        'puzzleId' => '$itemPath.puzzleId',
        _ => itemPath,
      };

  String _npcPath(String itemPath, ArgumentError error) => switch (error.name) {
    'id' => '$itemPath.id',
    'characterId' => '$itemPath.characterId',
    'position' => '$itemPath.position',
    'displayHeight' => '$itemPath.displayHeight',
    _ => itemPath,
  };

  String _enemyPath(String itemPath, ArgumentError error) =>
      switch (error.name) {
        'id' => '$itemPath.id',
        'enemyId' => '$itemPath.enemyId',
        'position' => '$itemPath.position',
        'hitboxSize' => '$itemPath.hitboxSize',
        'displayName' => '$itemPath.displayName',
        _ => itemPath,
      };

  String _definitionPath(ArgumentError error) => switch (error.name) {
    'id' => r'$.id',
    'spawnPoint' => r'$.spawn',
    'solidAreas' => r'$.solidAreas',
    'interactionZones' => r'$.interactionZones',
    'npcPlacements' => r'$.npcs',
    'enemyPlacements' => r'$.enemies',
    'displayName' => r'$.displayName',
    'objectiveLabel' => r'$.objectiveLabel',
    _ => jsonDocumentRoot,
  };
}
