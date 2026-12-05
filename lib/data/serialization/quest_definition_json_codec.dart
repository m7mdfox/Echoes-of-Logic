import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';

/// Decodes schema version 1 quest JSON into [QuestDefinition]s.
///
/// The codec validates the JSON shape and duplicate identities; semantic rules
/// live in the domain constructors. Every rejection is a [ContentFailure] whose
/// message starts with the JSON path of the offending value, for example
/// `$.quests[0].steps[1].objective`.
final class QuestDefinitionJsonCodec {
  const QuestDefinitionJsonCodec();

  static const int supportedSchemaVersion = 1;

  static const List<String> _rootFields = <String>['schemaVersion', 'quests'];
  static const List<String> _questFields = <String>[
    'id',
    'displayName',
    'steps',
  ];
  static const List<String> _stepFields = <String>['id', 'objective'];

  List<QuestDefinition> decode(String source) {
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

    final values = readJsonList(root, 'quests', jsonDocumentRoot);
    if (values.isEmpty) {
      throw const ContentFailure(
        r'$.quests: must not be empty',
        code: 'invalid_value',
      );
    }

    final quests = <QuestDefinition>[];
    final seenQuestIds = <String>{};
    for (var questIndex = 0; questIndex < values.length; questIndex++) {
      final questPath = '$jsonDocumentRoot.quests[$questIndex]';
      final quest = readJsonObject(values[questIndex], questPath);
      rejectUnknownJsonFields(quest, _questFields, questPath);
      final id = readJsonString(quest, 'id', questPath).trim();
      if (id.isEmpty) {
        throw ContentFailure(
          '${jsonChildPath(questPath, 'id')}: must not be empty',
          code: 'invalid_value',
        );
      }
      if (!seenQuestIds.add(id)) {
        throw ContentFailure(
          '${jsonChildPath(questPath, 'id')}: duplicate quest id "$id"',
          code: 'invalid_value',
        );
      }
      final displayName = readJsonString(quest, 'displayName', questPath);
      final steps = _decodeSteps(quest, questPath);
      try {
        quests.add(
          QuestDefinition(id: id, displayName: displayName, steps: steps),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(questPath, error);
      }
    }
    return List<QuestDefinition>.unmodifiable(quests);
  }

  List<QuestStep> _decodeSteps(Map<String, Object?> quest, String questPath) {
    final values = readJsonList(quest, 'steps', questPath);
    if (values.isEmpty) {
      throw ContentFailure(
        '${jsonChildPath(questPath, 'steps')}: must not be empty',
        code: 'invalid_value',
      );
    }
    final steps = <QuestStep>[];
    final seenStepIds = <String>{};
    for (var stepIndex = 0; stepIndex < values.length; stepIndex++) {
      final stepPath = '${jsonChildPath(questPath, 'steps')}[$stepIndex]';
      final step = readJsonObject(values[stepIndex], stepPath);
      rejectUnknownJsonFields(step, _stepFields, stepPath);
      final id = readJsonString(step, 'id', stepPath).trim();
      if (id.isEmpty) {
        throw ContentFailure(
          '${jsonChildPath(stepPath, 'id')}: must not be empty',
          code: 'invalid_value',
        );
      }
      if (!seenStepIds.add(id)) {
        throw ContentFailure(
          '${jsonChildPath(stepPath, 'id')}: duplicate step id "$id"',
          code: 'invalid_value',
        );
      }
      final objective = readJsonString(step, 'objective', stepPath);
      if (objective.trim().isEmpty) {
        throw ContentFailure(
          '${jsonChildPath(stepPath, 'objective')}: must not be empty',
          code: 'invalid_value',
        );
      }
      try {
        steps.add(QuestStep(id: id, objective: objective));
      } on ArgumentError catch (error) {
        throw invalidJsonValue(stepPath, error);
      }
    }
    return steps;
  }
}
