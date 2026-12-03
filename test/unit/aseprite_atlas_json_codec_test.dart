import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/aseprite_atlas_json_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = AsepriteAtlasJsonCodec();

  Map<String, Object?> frameJson({int x = 0, int duration = 100}) =>
      <String, Object?>{
        'frame': <String, Object?>{'x': x, 'y': 0, 'w': 16, 'h': 16},
        'rotated': false,
        'trimmed': false,
        'spriteSourceSize': <String, Object?>{'x': 0, 'y': 0, 'w': 16, 'h': 16},
        'sourceSize': <String, Object?>{'w': 16, 'h': 16},
        'duration': duration,
      };

  Map<String, Object?> metaJson() => <String, Object?>{
    'app': 'https://example.invalid/',
    'version': '1.3',
    'image': r'C:\Users\someone\sprite.png',
    'format': 'RGBA8888',
    'size': <String, Object?>{'w': 32, 'h': 16},
    'scale': '1',
    'frameTags': <Object?>[],
    'layers': <Object?>[
      <String, Object?>{
        'name': 'Layer 1',
        'opacity': 255,
        'blendMode': 'normal',
      },
    ],
  };

  Map<String, Object?> atlasJson() => <String, Object?>{
    'frames': <String, Object?>{
      'frame_a': frameJson(),
      'frame_b': frameJson(x: 16, duration: 150),
    },
    'meta': metaJson(),
  };

  Map<String, Object?> framesOf(Map<String, Object?> json) =>
      json['frames']! as Map<String, Object?>;

  Map<String, Object?> frameAt(Map<String, Object?> json, String key) =>
      framesOf(json)[key]! as Map<String, Object?>;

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

  group('valid atlases', () {
    test('decodes frame metadata without touching the image', () {
      final atlas = codec.decode(jsonEncode(atlasJson()));

      expect(atlas.imageWidth, 32);
      expect(atlas.imageHeight, 16);
      expect(atlas.frameKeys, <String>['frame_a', 'frame_b']);

      final first = atlas.frame('frame_a')!;
      expect(first.left, 0);
      expect(first.top, 0);
      expect(first.width, 16);
      expect(first.height, 16);
      expect(first.durationMs, 100);
      expect(first.right, 16);

      expect(atlas.frame('frame_b')!.left, 16);
      expect(atlas.frame('frame_b')!.durationMs, 150);
    });

    test('accepts frame keys containing spaces', () {
      final json = atlasJson();
      framesOf(json)['strip 0.ase'] = frameJson();

      final atlas = codec.decode(jsonEncode(json));

      expect(atlas.containsFrame('strip 0.ase'), isTrue);
    });

    test('accepts an atlas without optional meta fields', () {
      final json = atlasJson();
      final meta = json['meta']! as Map<String, Object?>;
      for (final key in <String>[
        'app',
        'version',
        'image',
        'format',
        'scale',
        'frameTags',
        'layers',
      ]) {
        meta.remove(key);
      }

      expect(codec.decode(jsonEncode(json)).imageWidth, 32);
    });
  });

  group('malformed input', () {
    test('rejects malformed JSON text', () {
      final failure = decodeFailure('{"frames":');

      expect(failure.code, 'malformed_json');
      expect(failure.message, startsWith(r'$:'));
    });

    test('rejects a non-object root', () {
      expectFailure(source: '[]', code: 'invalid_type', path: r'$');
    });
  });

  group('unsupported atlas features', () {
    test('rejects rotated frames', () {
      final json = atlasJson();
      frameAt(json, 'frame_a')['rotated'] = true;

      expectFailure(
        source: jsonEncode(json),
        code: 'unsupported_atlas_feature',
        path: r'$.frames.frame_a.rotated',
      );
    });

    test('rejects trimmed frames', () {
      final json = atlasJson();
      frameAt(json, 'frame_b')['trimmed'] = true;

      expectFailure(
        source: jsonEncode(json),
        code: 'unsupported_atlas_feature',
        path: r'$.frames.frame_b.trimmed',
      );
    });
  });

  group('invalid metadata', () {
    test('rejects a frame outside the atlas image', () {
      final json = atlasJson();
      (frameAt(json, 'frame_b')['frame']! as Map<String, Object?>)['x'] = 24;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.frames.frame_b.frame',
      );
    });

    test('rejects a source size that does not match the frame', () {
      final json = atlasJson();
      frameAt(json, 'frame_a')['sourceSize'] = <String, Object?>{
        'w': 8,
        'h': 16,
      };

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.frames.frame_a.sourceSize',
      );
    });

    test('rejects a sprite source rectangle that is not the full frame', () {
      final json = atlasJson();
      (frameAt(json, 'frame_a')['spriteSourceSize']!
              as Map<String, Object?>)['x'] =
          1;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.frames.frame_a.spriteSourceSize',
      );
    });

    test('rejects zero and negative frame durations', () {
      for (final duration in <int>[0, -100]) {
        final json = atlasJson();
        frameAt(json, 'frame_a')['duration'] = duration;

        expectFailure(
          source: jsonEncode(json),
          code: 'invalid_value',
          path: r'$.frames.frame_a.duration',
        );
      }
    });

    test('rejects a non-positive frame size', () {
      final json = atlasJson();
      (frameAt(json, 'frame_a')['frame']! as Map<String, Object?>)['w'] = 0;

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.frames.frame_a.frame',
      );
    });

    test('rejects an atlas without frames', () {
      final json = atlasJson()..['frames'] = <String, Object?>{};

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.frames',
      );
    });

    test('rejects a non-positive image size', () {
      final json = atlasJson();
      (json['meta']! as Map<String, Object?>)['size'] = <String, Object?>{
        'w': 0,
        'h': 16,
      };

      expectFailure(
        source: jsonEncode(json),
        code: 'invalid_value',
        path: r'$.meta.size',
      );
    });
  });

  group('shape validation', () {
    test('rejects missing fields with their JSON paths', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.frames',
          source: () {
            final json = atlasJson()..remove('frames');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.meta',
          source: () {
            final json = atlasJson()..remove('meta');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.meta.size',
          source: () {
            final json = atlasJson();
            (json['meta']! as Map<String, Object?>).remove('size');
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.frames.frame_a.duration',
          source: () {
            final json = atlasJson();
            frameAt(json, 'frame_a').remove('duration');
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

    test('rejects incorrectly typed fields with their JSON paths', () {
      final cases = <({String path, String Function() source})>[
        (
          path: r'$.frames',
          source: () => jsonEncode(atlasJson()..['frames'] = <Object?>[]),
        ),
        (
          path: r'$.frames.frame_a',
          source: () {
            final json = atlasJson();
            framesOf(json)['frame_a'] = 5;
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.frames.frame_a.duration',
          source: () {
            final json = atlasJson();
            frameAt(json, 'frame_a')['duration'] = '100';
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.meta.frameTags',
          source: () {
            final json = atlasJson();
            (json['meta']! as Map<String, Object?>)['frameTags'] = 'none';
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.meta.size.w',
          source: () {
            final json = atlasJson();
            (json['meta']! as Map<String, Object?>)['size'] = <String, Object?>{
              'w': 32.5,
              'h': 16,
            };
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
          path: r'$.slices',
          source: () => jsonEncode(atlasJson()..['slices'] = <Object?>[]),
        ),
        (
          path: r'$.meta.grid',
          source: () {
            final json = atlasJson();
            (json['meta']! as Map<String, Object?>)['grid'] = 8;
            return jsonEncode(json);
          },
        ),
        (
          path: r'$.frames.frame_a.filename',
          source: () {
            final json = atlasJson();
            frameAt(json, 'frame_a')['filename'] = 'frame_a.ase';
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
}
