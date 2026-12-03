import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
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

  static const String _root = r'$';

  static const List<String> _rootFields = <String>[
    'schemaVersion',
    'id',
    'bounds',
    'spawn',
    'solidAreas',
  ];
  static const List<String> _boundsFields = <String>['width', 'height'];
  static const List<String> _spawnFields = <String>['x', 'y'];
  static const List<String> _solidFields = <String>[
    'left',
    'top',
    'width',
    'height',
  ];

  /// Decodes [source] into a validated [WorldDefinition].
  WorldDefinition decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        '$_root: malformed JSON: ${error.message}',
        code: 'malformed_json',
      );
    }

    final root = _readObject(decoded, _root);
    _rejectUnknownFields(root, _rootFields, _root);
    _readSchemaVersion(root);

    final id = _readString(root, 'id', _root);
    final bounds = _decodeBounds(_readField(root, 'bounds', _root));
    final spawnPoint = _decodeSpawn(_readField(root, 'spawn', _root));
    final solidAreas = _decodeSolids(_readField(root, 'solidAreas', _root));

    return _buildDefinition(
      id: id,
      bounds: bounds,
      spawnPoint: spawnPoint,
      solidAreas: solidAreas,
    );
  }

  void _readSchemaVersion(Map<String, Object?> root) {
    final path = '$_root.schemaVersion';
    final value = _readField(root, 'schemaVersion', _root);
    if (value is! int) {
      throw ContentFailure('$path: expected an integer', code: 'invalid_type');
    }
    if (value != supportedSchemaVersion) {
      throw ContentFailure(
        '$path: unsupported schema version $value; '
        'expected $supportedSchemaVersion',
        code: 'unsupported_schema_version',
      );
    }
  }

  WorldBounds _decodeBounds(Object? value) {
    const path = r'$.bounds';
    final map = _readObject(value, path);
    _rejectUnknownFields(map, _boundsFields, path);
    final width = _readNumber(map, 'width', path);
    final height = _readNumber(map, 'height', path);
    try {
      return WorldBounds.centered(width: width, height: height);
    } on ArgumentError catch (error) {
      throw _invalidValue(path, error);
    }
  }

  WorldPoint _decodeSpawn(Object? value) {
    const path = r'$.spawn';
    final map = _readObject(value, path);
    _rejectUnknownFields(map, _spawnFields, path);
    return WorldPoint(
      x: _readNumber(map, 'x', path),
      y: _readNumber(map, 'y', path),
    );
  }

  List<WorldSolidArea> _decodeSolids(Object? value) {
    const path = r'$.solidAreas';
    if (value is! List<Object?>) {
      throw ContentFailure(
        '$path: expected a JSON array',
        code: 'invalid_type',
      );
    }

    final solidAreas = <WorldSolidArea>[];
    for (var index = 0; index < value.length; index++) {
      final itemPath = '$path[$index]';
      final map = _readObject(value[index], itemPath);
      _rejectUnknownFields(map, _solidFields, itemPath);
      final left = _readNumber(map, 'left', itemPath);
      final top = _readNumber(map, 'top', itemPath);
      final width = _readNumber(map, 'width', itemPath);
      final height = _readNumber(map, 'height', itemPath);
      try {
        solidAreas.add(
          WorldSolidArea(left: left, top: top, width: width, height: height),
        );
      } on ArgumentError catch (error) {
        throw _invalidValue(itemPath, error);
      }
    }
    return solidAreas;
  }

  WorldDefinition _buildDefinition({
    required String id,
    required WorldBounds bounds,
    required WorldPoint spawnPoint,
    required List<WorldSolidArea> solidAreas,
  }) {
    try {
      return WorldDefinition(
        id: id,
        bounds: bounds,
        spawnPoint: spawnPoint,
        solidAreas: solidAreas,
      );
    } on ArgumentError catch (error) {
      throw _invalidValue(_definitionPath(error), error);
    }
  }

  String _definitionPath(ArgumentError error) {
    final name = error.name;
    if (name == 'id') {
      return r'$.id';
    }
    if (name == 'spawnPoint') {
      return r'$.spawn';
    }
    if (name == 'solidAreas') {
      return r'$.solidAreas';
    }
    return _root;
  }

  Map<String, Object?> _readObject(Object? value, String path) {
    if (value is! Map<String, Object?>) {
      throw ContentFailure(
        '$path: expected a JSON object',
        code: 'invalid_type',
      );
    }
    return value;
  }

  Object? _readField(Map<String, Object?> map, String key, String parentPath) {
    final path = '$parentPath.$key';
    if (!map.containsKey(key)) {
      throw ContentFailure(
        '$path: required field is missing',
        code: 'missing_field',
      );
    }
    return map[key];
  }

  String _readString(Map<String, Object?> map, String key, String parentPath) {
    final path = '$parentPath.$key';
    final value = _readField(map, key, parentPath);
    if (value is! String) {
      throw ContentFailure('$path: expected a string', code: 'invalid_type');
    }
    return value;
  }

  double _readNumber(Map<String, Object?> map, String key, String parentPath) {
    final path = '$parentPath.$key';
    final value = _readField(map, key, parentPath);
    if (value is! num) {
      throw ContentFailure('$path: expected a number', code: 'invalid_type');
    }
    final number = value.toDouble();
    if (!number.isFinite) {
      throw ContentFailure(
        '$path: expected a finite number',
        code: 'non_finite_number',
      );
    }
    return number;
  }

  void _rejectUnknownFields(
    Map<String, Object?> map,
    List<String> allowed,
    String path,
  ) {
    for (final key in map.keys) {
      if (!allowed.contains(key)) {
        throw ContentFailure(
          '$path.$key: unknown field',
          code: 'unknown_field',
        );
      }
    }
  }

  ContentFailure _invalidValue(String path, ArgumentError error) {
    return ContentFailure('$path: ${error.message}', code: 'invalid_value');
  }
}
