import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';

/// Decodes schema version 1 dialogue JSON into a [DialogueSequence].
///
/// The codec validates only the JSON shape; semantic rules are enforced by the
/// domain constructor. Every rejection is a [ContentFailure] whose message
/// starts with the JSON path of the offending value, for example `$.lines[1]`.
final class DialogueSequenceJsonCodec {
  const DialogueSequenceJsonCodec();

  static const int supportedSchemaVersion = 1;

  static const List<String> _rootFields = <String>[
    'schemaVersion',
    'id',
    'speaker',
    'lines',
  ];

  DialogueSequence decode(String source) {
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
    final speaker = readJsonString(root, 'speaker', jsonDocumentRoot);
    final values = readJsonList(root, 'lines', jsonDocumentRoot);
    final lines = <String>[];
    for (var index = 0; index < values.length; index++) {
      final path = '$jsonDocumentRoot.lines[$index]';
      final value = values[index];
      if (value is! String) {
        throw ContentFailure('$path: expected a string', code: 'invalid_type');
      }
      if (value.trim().isEmpty) {
        throw ContentFailure('$path: must not be empty', code: 'invalid_value');
      }
      lines.add(value);
    }

    try {
      return DialogueSequence(id: id, speaker: speaker, lines: lines);
    } on ArgumentError catch (error) {
      throw invalidJsonValue(_definitionPath(error), error);
    }
  }

  String _definitionPath(ArgumentError error) => switch (error.name) {
    'id' => r'$.id',
    'speaker' => r'$.speaker',
    'lines' => r'$.lines',
    _ => jsonDocumentRoot,
  };
}
