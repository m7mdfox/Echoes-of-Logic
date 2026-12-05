import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = WorldDefinitionJsonCodec();

  Map<String, Object?> baseJson() => <String, Object?>{
    'schemaVersion': 1,
    'id': 'development-world',
    'bounds': <String, Object?>{'width': 1200, 'height': 900},
    'spawn': <String, Object?>{'x': 0, 'y': 0},
    'solidAreas': <Object?>[],
  };

  Map<String, Object?> solidJson() => <String, Object?>{
    'left': -360,
    'top': -210,
    'width': 120,
    'height': 80,
  };

  Map<String, Object?> objectAt(Map<String, Object?> json, String key) =>
      json[key]! as Map<String, Object?>;

  Map<String, Object?> solidAt(Map<String, Object?> json, int index) =>
      (json['solidAreas']! as List<Object?>)[index]! as Map<String, Object?>;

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

  group('valid documents', () {
    test('decodes a valid document into a WorldDefinition', () {
      final json = baseJson();
      (json['solidAreas']! as List<Object?>).add(solidJson());

      final definition = codec.decode(jsonEncode(json));

      expect(definition.id, 'development-world');
      expect(definition.bounds.width, closeTo(1200, 1e-9));
      expect(definition.bounds.height, closeTo(900, 1e-9));
      expect(definition.bounds.left, closeTo(-600, 1e-9));
      expect(definition.bounds.top, closeTo(-450, 1e-9));
      expect(definition.spawnPoint, const WorldPoint(x: 0, y: 0));

      final solid = definition.solidAreas.single;
      expect(solid.left, closeTo(-360, 1e-9));
      expect(solid.top, closeTo(-210, 1e-9));
      expect(solid.width, closeTo(120, 1e-9));
      expect(solid.height, closeTo(80, 1e-9));
    });

    test('decodes fractional coordinates', () {
      final json = baseJson();
      objectAt(json, 'bounds')['width'] = 640.5;
      objectAt(json, 'spawn')['x'] = -12.25;
      objectAt(json, 'spawn')['y'] = 30.75;

      final definition = codec.decode(jsonEncode(json));

      expect(definition.bounds.width, closeTo(640.5, 1e-9));
      expect(definition.spawnPoint, const WorldPoint(x: -12.25, y: 30.75));
    });

    test('accepts an empty solidAreas array', () {
      expect(codec.decode(jsonEncode(baseJson())).solidAreas, isEmpty);
    });
  });

  group('optional HUD metadata', () {
    test('decodes trimmed display name and objective label', () {
      final json = baseJson()
        ..['displayName'] = '  Pathmere  '
        ..['objectiveLabel'] = 'Explore the village';

      final definition = codec.decode(jsonEncode(json));

      expect(definition.displayName, 'Pathmere');
      expect(definition.objectiveLabel, 'Explore the village');
    });

    test('defaults both labels to null when omitted', () {
      final definition = codec.decode(jsonEncode(baseJson()));

      expect(definition.displayName, isNull);
      expect(definition.objectiveLabel, isNull);
    });

    test('rejects a non-string label', () {
      expectFailure(
        source: jsonEncode(baseJson()..['displayName'] = 5),
        code: 'invalid_type',
        path: r'$.displayName',
      );
    });

    test('rejects a blank label', () {
      expectFailure(
        source: jsonEncode(baseJson()..['objectiveLabel'] = '   '),
        code: 'invalid_value',
        path: r'$.objectiveLabel',
      );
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

  group('missing fields', () {
    test('rejects each missing field with its JSON path', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.schemaVersion',
          source: () {
            final json = baseJson()..remove('schemaVersion');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.id',
          source: () {
            final json = baseJson()..remove('id');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bounds',
          source: () {
            final json = baseJson()..remove('bounds');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.bounds.width',
          source: () {
            final json = baseJson();
            objectAt(json, 'bounds').remove('width');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.spawn.y',
          source: () {
            final json = baseJson();
            objectAt(json, 'spawn').remove('y');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.solidAreas',
          source: () {
            final json = baseJson()..remove('solidAreas');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.solidAreas[0].top',
          source: () {
            final json = baseJson();
            (json['solidAreas']! as List<Object?>).add(solidJson());
            solidAt(json, 0).remove('top');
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
  });

  group('incorrect types', () {
    test('rejects each incorrectly typed field with its JSON path', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.schemaVersion',
          source: () => jsonEncode(baseJson()..['schemaVersion'] = '1'),
        ),
        (path: r'$.id', source: () => jsonEncode(baseJson()..['id'] = 5)),
        (
          path: r'$.bounds',
          source: () => jsonEncode(baseJson()..['bounds'] = <Object?>[]),
        ),
        (
          path: r'$.bounds.width',
          source: () {
            final json = baseJson();
            objectAt(json, 'bounds')['width'] = '1200';
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.spawn.x',
          source: () {
            final json = baseJson();
            objectAt(json, 'spawn')['x'] = true;
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.solidAreas',
          source: () =>
              jsonEncode(baseJson()..['solidAreas'] = <String, Object?>{}),
        ),
        (
          path: r'$.solidAreas[0]',
          source: () => jsonEncode(baseJson()..['solidAreas'] = <Object?>[5]),
        ),
        (
          path: r'$.solidAreas[0].height',
          source: () {
            final json = baseJson();
            (json['solidAreas']! as List<Object?>).add(solidJson());
            solidAt(json, 0)['height'] = <Object?>[];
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
  });

  group('unknown fields', () {
    test('rejects unknown fields at every object level', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.tiles',
          source: () => jsonEncode(baseJson()..['tiles'] = 16),
        ),
        (
          path: r'$.bounds.left',
          source: () {
            final json = baseJson();
            objectAt(json, 'bounds')['left'] = -600;
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.spawn.z',
          source: () {
            final json = baseJson();
            objectAt(json, 'spawn')['z'] = 0;
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.solidAreas[0].color',
          source: () {
            final json = baseJson();
            (json['solidAreas']! as List<Object?>).add(solidJson());
            solidAt(json, 0)['color'] = 'grey';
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
  });

  group('schema version', () {
    test('rejects an unsupported schema version', () {
      for (final version in <int>[0, 2]) {
        expectFailure(
          source: jsonEncode(baseJson()..['schemaVersion'] = version),
          code: 'unsupported_schema_version',
          path: r'$.schemaVersion',
        );
      }
    });
  });

  group('non-finite numbers', () {
    String sourceWith(String path, String literal) => switch (path) {
      'bounds.width' =>
        '{"schemaVersion":1,"id":"w","bounds":{"width":$literal,"height":900},'
            '"spawn":{"x":0,"y":0},"solidAreas":[]}',
      'spawn.x' =>
        '{"schemaVersion":1,"id":"w","bounds":{"width":1200,"height":900},'
            '"spawn":{"x":$literal,"y":0},"solidAreas":[]}',
      'solidAreas[0].width' =>
        '{"schemaVersion":1,"id":"w","bounds":{"width":1200,"height":900},'
            '"spawn":{"x":0,"y":0},"solidAreas":['
            '{"left":0,"top":0,"width":$literal,"height":10}]}',
      _ => throw StateError('unexpected path $path'),
    };

    test('rejects non-finite numbers with their JSON paths', () {
      for (final path in <String>[
        'bounds.width',
        'spawn.x',
        'solidAreas[0].width',
      ]) {
        for (final literal in <String>['1e999', '-1e999']) {
          expectFailure(
            source: sourceWith(path, literal),
            code: 'non_finite_number',
            path: '\$.$path',
          );
        }
      }
    });
  });

  group('semantic validation through the domain', () {
    test('rejects non-positive bounds', () {
      final json = baseJson();
      objectAt(json, 'bounds')['width'] = 0;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.bounds',
      );
    });

    test('rejects a non-positive solid dimension', () {
      final json = baseJson();
      (json['solidAreas']! as List<Object?>).add(solidJson());
      solidAt(json, 0)['height'] = 0;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.solidAreas[0]',
      );
    });

    test('rejects exact duplicate solids', () {
      final json = baseJson();
      (json['solidAreas']! as List<Object?>)
        ..add(solidJson())
        ..add(solidJson());

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.solidAreas',
      );
    });

    test('rejects a spawn outside the world bounds', () {
      final json = baseJson();
      objectAt(json, 'spawn')['x'] = 10000;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.spawn',
      );
    });

    test('rejects a blank world identity', () {
      expectFailure(
        source: jsonEncode(baseJson()..['id'] = '   '),
        code: 'invalid_value',
        path: r'$.id',
      );
    });
  });
}
