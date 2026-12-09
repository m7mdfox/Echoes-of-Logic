import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/dialogue_sequence_json_codec.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_emotion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = DialogueSequenceJsonCodec();

  Map<String, Object?> baseJson() => <String, Object?>{
    'schemaVersion': 1,
    'id': 'pathmere_welcome_sign',
    'speaker': 'Welcome Sign',
    'lines': <Object?>['Welcome to Pathmere.', 'Follow the markers.'],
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

  test('decodes a valid dialogue sequence', () {
    final sequence = codec.decode(jsonEncode(baseJson()));

    expect(sequence.id, 'pathmere_welcome_sign');
    expect(sequence.speaker, 'Welcome Sign');
    expect(sequence.lines, hasLength(2));
    expect(sequence.lines.first, 'Welcome to Pathmere.');
  });

  test('decodes object lines with their own speaker and emotion', () {
    final json = baseJson()
      ..['lines'] = <Object?>[
        <String, Object?>{
          'speaker': 'Nia',
          'expression': 'happy',
          'text': 'Hi!',
        },
        'Plain line.',
      ];

    final sequence = codec.decode(jsonEncode(json));

    expect(sequence.lines, <String>['Hi!', 'Plain line.']);
    expect(sequence.entries, hasLength(2));
    expect(sequence.speakerAt(0), 'Nia');
    expect(sequence.speakerAt(1), 'Welcome Sign');
    expect(sequence.emotionAt(0), DialogueEmotion.happy);
    expect(sequence.emotionAt(1), isNull);
  });

  test('accepts the emotion synonyms used by the art', () {
    final json = baseJson()
      ..['lines'] = <Object?>[
        <String, Object?>{'text': 'Oh no.', 'expression': 'cry'},
        <String, Object?>{'text': 'What?', 'expression': 'amazed'},
        <String, Object?>{'text': 'Hm.', 'expression': 'normal'},
      ];
    final sequence = codec.decode(jsonEncode(json));
    expect(sequence.emotionAt(0), DialogueEmotion.sad);
    expect(sequence.emotionAt(1), DialogueEmotion.surprised);
    expect(sequence.emotionAt(2), DialogueEmotion.neutral);
  });

  test('rejects unsupported emotions with the line path', () {
    expectFailure(
      source: jsonEncode(
        baseJson()
          ..['lines'] = <Object?>[
            <String, Object?>{'text': 'Hi', 'expression': 'smug'},
          ],
      ),
      code: 'invalid_value',
      path: r'$.lines[0].expression',
    );
  });

  test('rejects blank object line text and unknown line fields', () {
    expectFailure(
      source: jsonEncode(
        baseJson()
          ..['lines'] = <Object?>[
            <String, Object?>{'text': '   '},
          ],
      ),
      code: 'invalid_value',
      path: r'$.lines[0].text',
    );
    expectFailure(
      source: jsonEncode(
        baseJson()
          ..['lines'] = <Object?>[
            <String, Object?>{'text': 'Hi', 'portrait': 'happy'},
          ],
      ),
      code: 'unknown_field',
      path: r'$.lines[0].portrait',
    );
  });

  test('rejects unknown root fields', () {
    final json = baseJson()..['portrait'] = 'normal';
    expectFailure(
      source: jsonEncode(json),
      code: 'unknown_field',
      path: r'$.portrait',
    );
  });

  test('rejects missing fields with path-specific failures', () {
    final cases = <({String path, String Function() source})>[
      (
        path: r'$.speaker',
        source: () => jsonEncode(baseJson()..remove('speaker')),
      ),
      (path: r'$.lines', source: () => jsonEncode(baseJson()..remove('lines'))),
      (
        path: r'$.lines[0]',
        source: () {
          final json = baseJson();
          (json['lines']! as List<Object?>)[0] = 5;
          return jsonEncode(json);
        },
      ),
    ];

    for (final testCase in cases) {
      expectFailure(
        source: testCase.source(),
        code: testCase.path == r'$.lines[0]' ? 'invalid_type' : 'missing_field',
        path: testCase.path,
      );
    }
  });

  test('rejects empty or blank lines with their index', () {
    expectFailure(
      source: jsonEncode(baseJson()..['lines'] = <Object?>['Hi', '   ']),
      code: 'invalid_value',
      path: r'$.lines[1]',
    );
    expectFailure(
      source: jsonEncode(baseJson()..['lines'] = <Object?>[]),
      code: 'invalid_value',
      path: r'$.lines',
    );
  });

  test('rejects a blank speaker at its path', () {
    expectFailure(
      source: jsonEncode(baseJson()..['speaker'] = '   '),
      code: 'invalid_value',
      path: r'$.speaker',
    );
  });

  test('decodes an optional quest trigger pair', () {
    final json = baseJson()
      ..['questId'] = 'pathmere_chapter_1'
      ..['questStepId'] = 'read_welcome_sign';
    final sequence = codec.decode(jsonEncode(json));
    expect(sequence.questId, 'pathmere_chapter_1');
    expect(sequence.questStepId, 'read_welcome_sign');
  });

  test('rejects a partial quest trigger pair', () {
    expectFailure(
      source: jsonEncode(baseJson()..['questId'] = 'pathmere_chapter_1'),
      code: 'missing_field',
      path: r'$.questStepId',
    );
    expectFailure(
      source: jsonEncode(baseJson()..['questStepId'] = 'read_welcome_sign'),
      code: 'missing_field',
      path: r'$.questId',
    );
  });

  test('rejects blank quest trigger values', () {
    final json = baseJson()
      ..['questId'] = '   '
      ..['questStepId'] = 'read_welcome_sign';
    expectFailure(
      source: jsonEncode(json),
      code: 'invalid_value',
      path: r'$.questId',
    );
  });

  test('leaves the trigger null when both are absent', () {
    final sequence = codec.decode(jsonEncode(baseJson()));
    expect(sequence.questId, isNull);
    expect(sequence.questStepId, isNull);
  });
}
