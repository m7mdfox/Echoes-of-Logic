import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/character_animation_manifest_json_codec.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = CharacterAnimationManifestJsonCodec();

  Map<String, Object?> bodyJson() => <String, Object?>{
        'id': 'walk_down',
        'state': 'walk',
        'facing': 'down',
        'atlas': 'characters/synthetic/walk_down.json',
        'frames': <Object?>['strip 1.ase', 'strip 0.ase'],
        'loop': true,
      };

  Map<String, Object?> reactionJson() => <String, Object?>{
        'id': 'charge',
        'atlas': 'characters/synthetic/charge.json',
        'frames': <Object?>['charge 0.ase', 'charge 1.ase'],
      };

  Map<String, Object?> portraitJson() => <String, Object?>{
        'id': 'normal',
        'atlas': 'characters/synthetic/normal.json',
        'frame': 'normal.ase',
      };

  Map<String, Object?> manifestJson() => <String, Object?>{
        'schemaVersion': 1,
        'id': 'synthetic_character',
        'requirements': <String, Object?>{
          'bodyStates': <Object?>[
            <String, Object?>{'state': 'walk', 'facings': <Object?>['down']},
          ],
          'reactions': <Object?>[],
          'portraits': <Object?>['normal'],
        },
        'bodyAnimations': <Object?>[bodyJson()],
        'reactions': <Object?>[reactionJson()],
        'portraits': <Object?>[portraitJson()],
      };

  List<Object?> bodyAnimationsOf(Map<String, Object?> json) =>
      json['bodyAnimations']! as List<Object?>;

  Map<String, Object?> bodyAt(Map<String, Object?> json, int index) =>
      bodyAnimationsOf(json)[index]! as Map<String, Object?>;

  Map<String, Object?> requirementsOf(Map<String, Object?> json) =>
      json['requirements']! as Map<String, Object?>;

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
    expect(
      failure.message,
      startsWith('$path:'),
      reason: 'source: $source; message: ${failure.message}',
    );
  }

  group('valid manifests', () {
    test('decodes body animations, reactions and portraits', () {
      final manifest = codec.decode(jsonEncode(manifestJson()));

      expect(manifest.id, 'synthetic_character');
      expect(
        manifest.requirements.bodyStates,
        <BodyAnimationState>[BodyAnimationState.walk],
      );
      expect(
        manifest.requirements.bodyRequirements.single.facings,
        <CharacterFacing>[CharacterFacing.down],
      );
      expect(manifest.requirements.reactions, isEmpty);
      expect(manifest.requirements.portraits, <String>['normal']);

      final body = manifest.bodyAnimations.single;
      expect(body.id, 'walk_down');
      expect(body.state, BodyAnimationState.walk);
      expect(body.facing, CharacterFacing.down);
      expect(body.atlasPath, 'characters/synthetic/walk_down.json');
      expect(body.frameKeys, <String>['strip 1.ase', 'strip 0.ase']);
      expect(body.loop, isTrue);

      expect(manifest.reactions.single.id, 'charge');
      expect(manifest.reactions.single.frameKeys, hasLength(2));
      expect(manifest.portraits.single.id, 'normal');
      expect(manifest.portraits.single.frameKey, 'normal.ase');
    });

    test('allows a body animation without a facing', () {
      final json = manifestJson();
      bodyAt(json, 0).remove('facing');
      requirementsOf(json)['bodyStates'] = <Object?>[
        <String, Object?>{'state': 'walk'},
      ];

      final manifest = codec.decode(jsonEncode(json));

      expect(manifest.bodyAnimations.single.facing, isNull);
      expect(manifest.requirements.bodyRequirements.single.facings, isEmpty);
    });

    test('allows empty collections when nothing is required', () {
      final json = manifestJson()
        ..['bodyAnimations'] = <Object?>[]
        ..['reactions'] = <Object?>[]
        ..['portraits'] = <Object?>[]
        ..['requirements'] = <String, Object?>{
          'bodyStates': <Object?>[],
          'reactions': <Object?>[],
          'portraits': <Object?>[],
        };

      final manifest = codec.decode(jsonEncode(json));

      expect(manifest.bodyAnimations, isEmpty);
      expect(manifest.reactions, isEmpty);
      expect(manifest.portraits, isEmpty);
    });
  });

  group('malformed input', () {
    test('rejects malformed JSON text', () {
      final failure = decodeFailure('{"schemaVersion":');

      expect(failure.code, 'malformed_json');
      expect(failure.message, startsWith(r'$:'));
    });

    test('rejects a non-object root', () {
      expectFailure(source: '[]', code: 'invalid_type', path: r'$');
    });
  });

  group('shape validation', () {
    test('rejects missing fields with their JSON paths', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.schemaVersion',
          source: () {
            final json = manifestJson()..remove('schemaVersion');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.id',
          source: () {
            final json = manifestJson()..remove('id');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.requirements',
          source: () {
            final json = manifestJson()..remove('requirements');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.requirements.bodyStates',
          source: () {
            final json = manifestJson();
            requirementsOf(json).remove('bodyStates');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations',
          source: () {
            final json = manifestJson()..remove('bodyAnimations');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations[0].frames',
          source: () {
            final json = manifestJson();
            bodyAt(json, 0).remove('frames');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations[0].loop',
          source: () {
            final json = manifestJson();
            bodyAt(json, 0).remove('loop');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.portraits[0].frame',
          source: () {
            final json = manifestJson();
            (json['portraits']! as List<Object?>)[0] = <String, Object?>{
              'id': 'normal',
              'atlas': 'characters/synthetic/normal.json',
            };
            return jsonEncode(json);
          },
        ),
      ];

      for (final testCase in cases) {
        expectFailure(
          source: testCase.source(),
          code: 'missing_field',
          path: testCase.path,
        );
      }
    });

    test('rejects a null optional facing instead of treating it as absent', () {
      final json = manifestJson();
      bodyAt(json, 0)['facing'] = null;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_type',
        path: r'$.bodyAnimations[0].facing',
      );
    });

    test('rejects incorrectly typed fields with their JSON paths', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.schemaVersion',
          source: () =>
              jsonEncode(manifestJson()..['schemaVersion'] = '1'),
        ),
        (
          path: r'$.id',
          source: () => jsonEncode(manifestJson()..['id'] = 5),
        ),
        (
          path: r'$.requirements',
          source: () =>
              jsonEncode(manifestJson()..['requirements'] = <Object?>[]),
        ),
        (
          path: r'$.requirements.reactions[0]',
          source: () {
            final json = manifestJson();
            requirementsOf(json)['reactions'] = <Object?>[5];
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations',
          source: () => jsonEncode(
            manifestJson()..['bodyAnimations'] = <String, Object?>{},
          ),
        ),
        (
          path: r'$.bodyAnimations[0]',
          source: () => jsonEncode(
            manifestJson()..['bodyAnimations'] = <Object?>[5],
          ),
        ),
        (
          path: r'$.bodyAnimations[0].loop',
          source: () {
            final json = manifestJson();
            bodyAt(json, 0)['loop'] = 'false';
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations[0].frames[1]',
          source: () {
            final json = manifestJson();
            bodyAt(json, 0)['frames'] = <Object?>['strip 0.ase', 5];
            return jsonEncode(json);
          },
        ),
      ];

      for (final testCase in cases) {
        expectFailure(
          source: testCase.source(),
          code: 'invalid_type',
          path: testCase.path,
        );
      }
    });

    test('rejects unknown fields at every object level', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.displayHeight',
          source: () =>
              jsonEncode(manifestJson()..['displayHeight'] = 64),
        ),
        (
          path: r'$.requirements.facings',
          source: () {
            final json = manifestJson();
            requirementsOf(json)['facings'] = <Object?>['down'];
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bodyAnimations[0].frameRate',
          source: () {
            final json = manifestJson();
            bodyAt(json, 0)['frameRate'] = 10;
            return jsonEncode(json);
          },
        ),
      ];

      for (final testCase in cases) {
        expectFailure(
          source: testCase.source(),
          code: 'unknown_field',
          path: testCase.path,
        );
      }
    });

    test('rejects an unsupported schema version', () {
      for (final version in <int>[0, 2]) {
        expectFailure(
          source: jsonEncode(manifestJson()..['schemaVersion'] = version),
          code: 'unsupported_schema_version',
          path: r'$.schemaVersion',
        );
      }
    });
  });

  group('semantic validation through the domain', () {
    test('rejects invalid state and facing identifiers', () {
      final stateJson = manifestJson();
      bodyAt(stateJson, 0)['state'] = 'Walk';

      expectFailure(
        source: jsonEncode(stateJson),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].state',
      );

      final facingJson = manifestJson();
      bodyAt(facingJson, 0)['facing'] = 'North';

      expectFailure(
        source: jsonEncode(facingJson),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].facing',
      );
    });

    test('rejects blank ids', () {
      expectFailure(
        source: jsonEncode(manifestJson()..['id'] = '   '),
        code: 'invalid_value',
        path: r'$.id',
      );

      final json = manifestJson();
      bodyAt(json, 0)['id'] = '';
      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].id',
      );
    });

    test('rejects an empty frame list', () {
      final json = manifestJson();
      bodyAt(json, 0)['frames'] = <Object?>[];

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].frames',
      );
    });

    test('rejects absolute or Windows atlas paths', () {
      for (final path in <String>[
        '/assets/atlas.json',
        r'assets\\atlas.json',
        '../atlas.json',
      ]) {
        final json = manifestJson();
        bodyAt(json, 0)['atlas'] = path;

        expectFailure(
          source: jsonEncode(json),
          code: 'invalid_value',
          path: r'$.bodyAnimations[0].atlas',
        );
      }
    });

    test('rejects duplicate animation ids', () {
      final json = manifestJson();
      bodyAnimationsOf(json).add(bodyJson());

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bodyAnimations',
      );
    });

    test('rejects unmet state and direction requirements', () {
      final missingState = manifestJson();
      requirementsOf(missingState)['bodyStates'] = <Object?>[
        <String, Object?>{'state': 'idle'},
      ];

      expectFailure(
        source: jsonEncode(missingState),
        code: 'invalid_value',
        path: r'$.requirements',
      );

      final missingDirection = manifestJson();
      requirementsOf(missingDirection)['bodyStates'] = <Object?>[
        <String, Object?>{
          'state': 'walk',
          'facings': <Object?>['left'],
        },
      ];

      expectFailure(
        source: jsonEncode(missingDirection),
        code: 'invalid_value',
        path: r'$.requirements',
      );
    });

    test('rejects invalid requirement state and facing identifiers', () {
      final invalidState = manifestJson();
      requirementsOf(invalidState)['bodyStates'] = <Object?>[
        <String, Object?>{'state': 'Walk'},
      ];

      expectFailure(
        source: jsonEncode(invalidState),
        code: 'invalid_value',
        path: r'$.requirements.bodyStates[0].state',
      );

      final invalidFacing = manifestJson();
      requirementsOf(invalidFacing)['bodyStates'] = <Object?>[
        <String, Object?>{
          'state': 'walk',
          'facings': <Object?>['North'],
        },
      ];

      expectFailure(
        source: jsonEncode(invalidFacing),
        code: 'invalid_value',
        path: r'$.requirements.bodyStates[0].facings[0]',
      );
    });

    test('rejects malformed requirement entries', () {
      final notAnObject = manifestJson();
      requirementsOf(notAnObject)['bodyStates'] = <Object?>['walk'];

      expectFailure(
        source: jsonEncode(notAnObject),
        code: 'invalid_type',
        path: r'$.requirements.bodyStates[0]',
      );

      final missingState = manifestJson();
      requirementsOf(missingState)['bodyStates'] = <Object?>[
        <String, Object?>{'facings': <Object?>['down']},
      ];

      expectFailure(
        source: jsonEncode(missingState),
        code: 'missing_field',
        path: r'$.requirements.bodyStates[0].state',
      );

      final unknownField = manifestJson();
      requirementsOf(unknownField)['bodyStates'] = <Object?>[
        <String, Object?>{
          'state': 'walk',
          'directions': <Object?>['down'],
        },
      ];

      expectFailure(
        source: jsonEncode(unknownField),
        code: 'unknown_field',
        path: r'$.requirements.bodyStates[0].directions',
      );
    });

    test('accepts additional directions beyond the requirement', () {
      final json = manifestJson();
      bodyAnimationsOf(json).add(
          <String, Object?>{...bodyJson(), 'id': 'walk_up', 'facing': 'up'});

      final manifest = codec.decode(jsonEncode(json));

      expect(manifest.bodyAnimations, hasLength(2));
      expect(
        manifest.requirements.bodyRequirements.single.facings,
        <CharacterFacing>[CharacterFacing.down],
      );
    });

    test('rejects duplicate requirement entries', () {
      final duplicatePortraits = manifestJson();
      requirementsOf(duplicatePortraits)['portraits'] = <Object?>[
        'normal',
        'normal',
      ];

      expectFailure(
        source: jsonEncode(duplicatePortraits),
        code: 'invalid_value',
        path: r'$.requirements.portraits',
      );

      final duplicateStates = manifestJson();
      requirementsOf(duplicateStates)['bodyStates'] = <Object?>[
        <String, Object?>{'state': 'walk'},
        <String, Object?>{
          'state': 'walk',
          'facings': <Object?>['up'],
        },
      ];

      expectFailure(
        source: jsonEncode(duplicateStates),
        code: 'invalid_value',
        path: r'$.bodyStates',
      );
    });
  });

  group('path-safety regression for mixed-forward-slash backslash paths', () {
    test('rejects a single backslash in an otherwise forward-slash path', () {
      final json = manifestJson();
      bodyAt(json, 0)['atlas'] = 'assets/foo\\bar.json';

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].atlas',
      );
    });

    test('rejects a single backslash using a raw-string literal', () {
      final json = manifestJson();
      bodyAt(json, 0)['atlas'] = r'assets/foo\bar.json';

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bodyAnimations[0].atlas',
      );
    });
  });
}
