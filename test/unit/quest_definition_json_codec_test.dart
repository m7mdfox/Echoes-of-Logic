import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/quest_definition_json_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = QuestDefinitionJsonCodec();

  Map<String, Object?> baseJson() => <String, Object?>{
    'schemaVersion': 1,
    'quests': <Object?>[
      <String, Object?>{
        'id': 'q',
        'displayName': 'Quest',
        'steps': <Object?>[
          <String, Object?>{'id': 's', 'objective': 'Do it'},
        ],
      },
    ],
  };

  ContentFailure decodeFailure(String source) {
    try {
      codec.decode(source);
    } on ContentFailure catch (failure) {
      return failure;
    }
    fail('Expected a ContentFailure');
  }

  void expectFailure(String source, String code, String path) {
    final failure = decodeFailure(source);
    expect(failure.code, code);
    expect(failure.message, startsWith('$path:'));
  }

  test('decodes a valid quest list', () {
    final quests = codec.decode(jsonEncode(baseJson()));
    expect(quests, hasLength(1));
    expect(quests.single.id, 'q');
    expect(quests.single.displayName, 'Quest');
    expect(quests.single.steps.single.id, 's');
    expect(quests.single.steps.single.objective, 'Do it');
  });

  test('rejects unknown root fields', () {
    final json = baseJson()..['extra'] = 1;
    expectFailure(jsonEncode(json), 'unknown_field', r'$.extra');
  });

  test('rejects unknown quest fields', () {
    final json = baseJson();
    ((json['quests'] as List<Object?>)[0] as Map<String, Object?>)['extra'] = 1;
    expectFailure(jsonEncode(json), 'unknown_field', r'$.quests[0].extra');
  });

  test('rejects unknown step fields', () {
    final json = baseJson();
    final step =
        ((((json['quests'] as List<Object?>)[0]
                    as Map<String, Object?>)['steps'])
                as List<Object?>)[0]
            as Map<String, Object?>;
    step['extra'] = 1;
    expectFailure(
      jsonEncode(json),
      'unknown_field',
      r'$.quests[0].steps[0].extra',
    );
  });

  test('rejects empty quests and steps', () {
    expectFailure(
      jsonEncode(baseJson()..['quests'] = <Object?>[]),
      'invalid_value',
      r'$.quests',
    );
    final json = baseJson();
    final quest = (json['quests'] as List<Object?>)[0] as Map<String, Object?>;
    quest['steps'] = <Object?>[];
    expectFailure(jsonEncode(json), 'invalid_value', r'$.quests[0].steps');
  });

  test('rejects duplicate quest and step ids', () {
    final json = baseJson();
    (json['quests'] as List<Object?>).add(
      (json['quests'] as List<Object?>).first,
    );
    expectFailure(jsonEncode(json), 'invalid_value', r'$.quests[1].id');

    final stepJson = baseJson();
    final steps =
        (((stepJson['quests'] as List<Object?>)[0]
                as Map<String, Object?>)['steps'])
            as List<Object?>;
    steps.add(steps.first);
    expectFailure(
      jsonEncode(stepJson),
      'invalid_value',
      r'$.quests[0].steps[1].id',
    );
  });

  test('rejects blank values at their paths', () {
    final json = baseJson();
    final quest = (json['quests'] as List<Object?>)[0] as Map<String, Object?>;
    quest['id'] = '   ';
    expectFailure(jsonEncode(json), 'invalid_value', r'$.quests[0].id');

    final stepJson = baseJson();
    final step =
        ((((stepJson['quests'] as List<Object?>)[0]
                    as Map<String, Object?>)['steps'])
                as List<Object?>)[0]
            as Map<String, Object?>;
    step['objective'] = '   ';
    expectFailure(
      jsonEncode(stepJson),
      'invalid_value',
      r'$.quests[0].steps[0].objective',
    );
  });

  test('rejects a missing field with its path', () {
    final json = baseJson()..remove('quests');
    expectFailure(jsonEncode(json), 'missing_field', r'$.quests');
  });

  test('rejects malformed JSON', () {
    final failure = decodeFailure('{bad');
    expect(failure.code, 'malformed_json');
    expect(failure.message, startsWith(r'$:'));
  });
}
