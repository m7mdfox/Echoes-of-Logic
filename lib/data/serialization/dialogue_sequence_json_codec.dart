import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_emotion.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_line.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';

/// Decodes schema version 1 dialogue JSON into a [DialogueSequence].
///
/// A line may be a plain string (the root `speaker` says it, plain text) or an
/// object with `text`, an optional `speaker` and an optional `expression`:
///
/// ```json
/// "lines": [
///   "A plain line.",
///   { "speaker": "Nia", "expression": "happy", "text": "Hi!" }
/// ]
/// ```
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
    'questId',
    'questStepId',
  ];

  static const List<String> _lineFields = <String>[
    'text',
    'speaker',
    'expression',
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
    if (speaker.trim().isEmpty) {
      throw ContentFailure(
        '${jsonChildPath(jsonDocumentRoot, 'speaker')}: must not be empty',
        code: 'invalid_value',
      );
    }
    final values = readJsonList(root, 'lines', jsonDocumentRoot);
    final lines = <DialogueLine>[];
    for (var index = 0; index < values.length; index++) {
      final path = '$jsonDocumentRoot.lines[$index]';
      lines.add(_decodeLine(values[index], path));
    }

    final questId = _decodeOptionalString(root, 'questId');
    final questStepId = _decodeOptionalString(root, 'questStepId');
    if (questId != null && questStepId == null) {
      throw ContentFailure(
        '${jsonChildPath(jsonDocumentRoot, 'questStepId')}: required when '
        'questId is present',
        code: 'missing_field',
      );
    }
    if (questStepId != null && questId == null) {
      throw ContentFailure(
        '${jsonChildPath(jsonDocumentRoot, 'questId')}: required when '
        'questStepId is present',
        code: 'missing_field',
      );
    }

    try {
      return DialogueSequence.script(
        id: id,
        speaker: speaker,
        lines: lines,
        questId: questId,
        questStepId: questStepId,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(_definitionPath(error), error);
    }
  }

  /// Decodes one plain-string or object line.
  DialogueLine _decodeLine(Object? value, String path) {
    if (value is String) {
      if (value.trim().isEmpty) {
        throw ContentFailure('$path: must not be empty', code: 'invalid_value');
      }
      return DialogueLine(text: value);
    }
    if (value is! Map<String, Object?>) {
      throw ContentFailure(
        '$path: expected a string or a line object',
        code: 'invalid_type',
      );
    }
    rejectUnknownJsonFields(value, _lineFields, path);
    final text = readJsonString(value, 'text', path);
    if (text.trim().isEmpty) {
      throw ContentFailure(
        '$path.text: must not be empty',
        code: 'invalid_value',
      );
    }
    String? lineSpeaker;
    if (value.containsKey('speaker')) {
      lineSpeaker = readJsonString(value, 'speaker', path);
      if (lineSpeaker.trim().isEmpty) {
        throw ContentFailure(
          '$path.speaker: must not be empty',
          code: 'invalid_value',
        );
      }
    }
    DialogueEmotion? emotion;
    if (value.containsKey('expression')) {
      final tag = readJsonString(value, 'expression', path);
      emotion = DialogueEmotion.tryParse(tag);
      if (emotion == null) {
        throw ContentFailure(
          '$path.expression: unsupported emotion "$tag"',
          code: 'invalid_value',
        );
      }
    }
    return DialogueLine(text: text, speaker: lineSpeaker, emotion: emotion);
  }

  /// Reads an optional non-blank string, rejecting blank values at their path.
  String? _decodeOptionalString(Map<String, Object?> root, String key) {
    if (!root.containsKey(key)) {
      return null;
    }
    final value = readJsonString(root, key, jsonDocumentRoot);
    if (value.trim().isEmpty) {
      throw ContentFailure(
        '${jsonChildPath(jsonDocumentRoot, key)}: must not be empty',
        code: 'invalid_value',
      );
    }
    return value.trim();
  }

  String _definitionPath(ArgumentError error) => switch (error.name) {
    'id' => r'$.id',
    'speaker' => r'$.speaker',
    'lines' => r'$.lines',
    'questId' => r'$.questId',
    'questStepId' => r'$.questStepId',
    _ => jsonDocumentRoot,
  };
}
