import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/serialization/character_animation_manifest_json_codec.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

const String _manifestPath = 'assets/game_data/characters/synthetic.json';
const String _walkAtlasPath = 'assets/images/characters/synthetic/walk.json';
const String _portraitAtlasPath =
    'assets/images/characters/synthetic/portraits.json';

String _atlasJson(List<String> frameKeys, {int frameWidth = 16}) =>
    jsonEncode(<String, Object?>{
      'frames': <String, Object?>{
        for (var index = 0; index < frameKeys.length; index++)
          frameKeys[index]: <String, Object?>{
            'frame': <String, Object?>{
              'x': index * frameWidth,
              'y': 0,
              'w': frameWidth,
              'h': frameWidth,
            },
            'rotated': false,
            'trimmed': false,
            'spriteSourceSize': <String, Object?>{
              'x': 0,
              'y': 0,
              'w': frameWidth,
              'h': frameWidth,
            },
            'sourceSize': <String, Object?>{'w': frameWidth, 'h': frameWidth},
            'duration': 100,
          },
      },
      'meta': <String, Object?>{
        'format': 'RGBA8888',
        'size': <String, Object?>{
          'w': frameWidth * frameKeys.length,
          'h': frameWidth,
        },
      },
    });

String _manifestJson({String atlas = 'assets/foo\\\\bar.json'}) =>
    jsonEncode(<String, Object?>{
      'schemaVersion': 1,
      'id': 'synthetic',
      'requirements': <String, Object?>{
        'bodyStates': <Object?>[
          <String, Object?>{
            'state': 'walk',
            'facings': <Object?>['down'],
          },
        ],
        'reactions': <Object?>[],
        'portraits': <Object?>['normal'],
      },
      'bodyAnimations': <Object?>[
        <String, Object?>{
          'id': 'walk_down',
          'state': 'walk',
          'facing': 'down',
          'atlas': atlas,
          'frames': <Object?>['walk 0'],
          'loop': true,
        },
      ],
      'reactions': <Object?>[],
      'portraits': <Object?>[
        <String, Object?>{
          'id': 'normal',
          'atlas': _portraitAtlasPath,
          'frame': 'normal',
        },
      ],
    });

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource(Map<String, String> assets) : _assets = Map.of(assets);

  final Map<String, String> _assets;
  final List<String> readPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    readPaths.add(assetPath);
    final text = _assets[assetPath];
    if (text == null) {
      throw ContentFailure(
        'Asset "$assetPath" could not be read: missing',
        code: 'asset_unavailable',
      );
    }
    return text;
  }
}

Map<String, String> _validAssets({String? manifest}) => <String, String>{
  _manifestPath: manifest ?? _manifestJson(atlas: _walkAtlasPath),
  _walkAtlasPath: _atlasJson(<String>['walk 0']),
  _portraitAtlasPath: _atlasJson(<String>['normal']),
};

AssetCharacterAnimationRepository _repository(_FakeAssetTextSource source) =>
    AssetCharacterAnimationRepository(textSource: source);

void main() {
  group('source backslash rejection (regression)', () {
    test('asset character animation repository rejects a single backslash in a '
        'forward-slash path', () async {
      final assets = _validAssets(
        manifest: _manifestJson(), // uses default atlas with backslash
      );
      final source = _FakeAssetTextSource(assets);

      await expectLater(
        _repository(source).loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>().having(
            (failure) => failure.code,
            'code',
            'invalid_value',
          ),
        ),
      );
    });

    test(
      'manifest codec rejects a single backslash in a forward-slash path',
      () {
        const codec = CharacterAnimationManifestJsonCodec();
        final manifest = _manifestJson();
        expect(
          () => codec.decode(manifest),
          throwsA(
            isA<ContentFailure>().having(
              (failure) => failure.code,
              'code',
              'invalid_value',
            ),
          ),
        );
      },
    );

    test('two-backslash Windows path is still rejected by both', () {
      const codec = CharacterAnimationManifestJsonCodec();
      final manifest = jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'id': 'synthetic',
        'requirements': <String, Object?>{
          'bodyStates': <Object?>[
            <String, Object?>{
              'state': 'walk',
              'facings': <Object?>['down'],
            },
          ],
          'reactions': <Object?>[],
          'portraits': <Object?>['normal'],
        },
        'bodyAnimations': <Object?>[
          <String, Object?>{
            'id': 'walk_down',
            'state': 'walk',
            'facing': 'down',
            'atlas': r'assets\foo\bar.json',
            'frames': <Object?>['walk 0'],
            'loop': true,
          },
        ],
        'reactions': <Object?>[],
        'portraits': <Object?>[
          <String, Object?>{
            'id': 'normal',
            'atlas': _portraitAtlasPath,
            'frame': 'normal',
          },
        ],
      });
      expect(
        () => codec.decode(manifest),
        throwsA(
          isA<ContentFailure>().having(
            (failure) => failure.code,
            'code',
            'invalid_value',
          ),
        ),
      );
    });

    test('valid forward-slash paths continue to pass', () async {
      final source = _FakeAssetTextSource(_validAssets());
      final set = await _repository(
        source,
      ).loadCharacterAnimationSet('synthetic');
      expect(set.characterId, 'synthetic');
      expect(set.atlases.containsKey(_walkAtlasPath), isTrue);
    });
  });
}
