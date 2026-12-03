import 'package:echoes_of_logic/core/errors/app_failure.dart';

/// JSON path of the document root, used as the prefix of every failure message.
const String jsonDocumentRoot = r'$';

final RegExp _identifierPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

/// Builds the JSON path of [key] below [parentPath].
///
/// Identifier-like keys stay dot-separated (`$.spawn`); any other key is
/// bracket-quoted (`$.frames["walk 0.ase"]`), so atlas frame names containing
/// spaces still produce precise failure paths.
String jsonChildPath(String parentPath, String key) =>
    _identifierPattern.hasMatch(key)
    ? '$parentPath.$key'
    : '$parentPath["$key"]';

/// Reads [value] as a JSON object, rejecting any other JSON value.
Map<String, Object?> readJsonObject(Object? value, String path) {
  if (value is! Map<String, Object?>) {
    throw ContentFailure('$path: expected a JSON object', code: 'invalid_type');
  }
  return value;
}

/// Reads a mandatory field without interpreting its value.
Object? readJsonField(Map<String, Object?> map, String key, String parentPath) {
  final path = jsonChildPath(parentPath, key);
  if (!map.containsKey(key)) {
    throw ContentFailure(
      '$path: required field is missing',
      code: 'missing_field',
    );
  }
  return map[key];
}

String readJsonString(Map<String, Object?> map, String key, String parentPath) {
  final path = jsonChildPath(parentPath, key);
  final value = readJsonField(map, key, parentPath);
  if (value is! String) {
    throw ContentFailure('$path: expected a string', code: 'invalid_type');
  }
  return value;
}

int readJsonInteger(Map<String, Object?> map, String key, String parentPath) {
  final path = jsonChildPath(parentPath, key);
  final value = readJsonField(map, key, parentPath);
  if (value is! int) {
    throw ContentFailure('$path: expected an integer', code: 'invalid_type');
  }
  return value;
}

double readJsonNumber(Map<String, Object?> map, String key, String parentPath) {
  final path = jsonChildPath(parentPath, key);
  final value = readJsonField(map, key, parentPath);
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

bool readJsonBoolean(Map<String, Object?> map, String key, String parentPath) {
  final path = jsonChildPath(parentPath, key);
  final value = readJsonField(map, key, parentPath);
  if (value is! bool) {
    throw ContentFailure('$path: expected a boolean', code: 'invalid_type');
  }
  return value;
}

List<Object?> readJsonList(
  Map<String, Object?> map,
  String key,
  String parentPath,
) {
  final path = jsonChildPath(parentPath, key);
  final value = readJsonField(map, key, parentPath);
  if (value is! List<Object?>) {
    throw ContentFailure('$path: expected a JSON array', code: 'invalid_type');
  }
  return value;
}

Map<String, Object?> readJsonObjectField(
  Map<String, Object?> map,
  String key,
  String parentPath,
) {
  final path = jsonChildPath(parentPath, key);
  return readJsonObject(readJsonField(map, key, parentPath), path);
}

/// Rejects any field not listed in [allowed], so schema changes require a
/// deliberate code change instead of being silently ignored.
void rejectUnknownJsonFields(
  Map<String, Object?> map,
  List<String> allowed,
  String path,
) {
  for (final key in map.keys) {
    if (!allowed.contains(key)) {
      throw ContentFailure(
        '${jsonChildPath(path, key)}: unknown field',
        code: 'unknown_field',
      );
    }
  }
}

/// Reads and validates the mandatory `schemaVersion` field.
void requireJsonSchemaVersion(
  Map<String, Object?> root, {
  required int supported,
  String parentPath = jsonDocumentRoot,
}) {
  final path = jsonChildPath(parentPath, 'schemaVersion');
  final value = readJsonField(root, 'schemaVersion', parentPath);
  if (value is! int) {
    throw ContentFailure('$path: expected an integer', code: 'invalid_type');
  }
  if (value != supported) {
    throw ContentFailure(
      '$path: unsupported schema version $value; expected $supported',
      code: 'unsupported_schema_version',
    );
  }
}

/// Maps a domain [ArgumentError] at [path] to a [ContentFailure].
ContentFailure invalidJsonValue(String path, ArgumentError error) =>
    ContentFailure('$path: ${error.message}', code: 'invalid_value');
