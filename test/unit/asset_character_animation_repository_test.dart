import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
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
            'sourceSize': <String, Object?>{
              'w': frameWidth,
              'h': frameWidth,
            },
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

String _manifestJson({
  String id = 'synthetic',
  String walkAtlas = _walkAtlasPath,
  String portraitAtlas = _portraitAtlasPath,
  List<Object?>? walkFrames,
}) => jsonEncode(<String, Object?>{
  'schemaVersion': 1,
  'id': id,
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
      'atlas': walkAtlas,
      'frames': walkFrames ?? <Object?>['walk 0'],
      'loop': true,
    },
    <String, Object?>{
      'id': 'walk_up',
      'state': 'walk',
      'facing': 'up',
      'atlas': walkAtlas,
      'frames': <Object?>['walk 1'],
      'loop': true,
    },
  ],
  'reactions': <Object?>[],
  'portraits': <Object?>[
    <String, Object?>{
      'id': 'normal',
      'atlas': portraitAtlas,
      'frame': 'normal',
    },
  ],
});

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource(Map<String, String> assets) : _assets = Map.of(assets);

  final Map<String, String> _assets;
  final List<String> readPaths = <String>[];
  final Map<String, int> readCounts = <String, int>{};

  @override
  Future<String> readText(String assetPath) async {
    readPaths.add(assetPath);
    readCounts.update(assetPath, (count) => count + 1, ifAbsent: () => 1);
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

Map<String, String> _validAssets({String? manifest, String? walkAtlas}) =>
    <String, String>{
      _manifestPath: manifest ?? _manifestJson(),
      _walkAtlasPath: walkAtlas ?? _atlasJson(<String>['walk 0', 'walk 1']),
      _portraitAtlasPath: _atlasJson(<String>['normal']),
    };

AssetCharacterAnimationRepository _repository(_FakeAssetTextSource source) =>
    AssetCharacterAnimationRepository(textSource: source);

void main() {
  group('successful loading', () {
    test('assembles the validated manifest and atlas metadata', () async {
      final set = await _repository(
        _FakeAssetTextSource(_validAssets()),
      ).loadCharacterAnimationSet('synthetic');

      expect(set.characterId, 'synthetic');
      expect(set.bodyAnimations, hasLength(2));
      expect(set.reactions, isEmpty);
      expect(set.portraits.single.id, 'normal');
      expect(set.atlases.keys, <String>[_walkAtlasPath, _portraitAtlasPath]);

      final walkAtlas = set.atlasFor(_walkAtlasPath);
      expect(walkAtlas.frameKeys, <String>['walk 0', 'walk 1']);
      expect(walkAtlas.frame('walk 1')!.left, 16);
      expect(set.atlasFor(_portraitAtlasPath).frame('normal'), isNotNull);
    });

    test('reads every unique atlas once in first-reference order', () async {
      final source = _FakeAssetTextSource(_validAssets());

      await _repository(source).loadCharacterAnimationSet('synthetic');

      expect(source.readPaths, <String>[
        _manifestPath,
        _walkAtlasPath,
        _portraitAtlasPath,
      ]);
      expect(source.readCounts[_manifestPath], 1);
      expect(source.readCounts[_walkAtlasPath], 1);
      expect(source.readCounts[_portraitAtlasPath], 1);
    });

    test('returns unmodifiable collections', () async {
      final set = await _repository(
        _FakeAssetTextSource(_validAssets()),
      ).loadCharacterAnimationSet('synthetic');

      expect(
        () =>
            set.atlases['assets/other.json'] = set.atlasFor(_walkAtlasPath),
        throwsUnsupportedError,
      );
      expect(
        () => set.bodyAnimations.add(set.bodyAnimations.first),
        throwsUnsupportedError,
      );
      expect(() => set.reactions.clear(), throwsUnsupportedError);
      expect(() => set.portraits.clear(), throwsUnsupportedError);
    });
  });

  group('missing assets', () {
    test('propagates a missing manifest without reading atlases', () async {
      final source = _FakeAssetTextSource(<String, String>{});

      await expectLater(
        _repository(source).loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'asset_unavailable')
              .having(
                (failure) => failure.message,
                'message',
                contains(_manifestPath),
              ),
        ),
      );
      expect(source.readPaths, <String>[_manifestPath]);
    });

    test('propagates a missing atlas with its asset path', () async {
      final assets = _validAssets()..remove(_walkAtlasPath);
      final source = _FakeAssetTextSource(assets);

      await expectLater(
        _repository(source).loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'asset_unavailable')
              .having(
                (failure) => failure.message,
                'message',
                contains(_walkAtlasPath),
              ),
        ),
      );
      expect(source.readPaths, <String>[_manifestPath, _walkAtlasPath]);
    });
  });

  group('malformed content', () {
    test('reports a malformed manifest', () async {
      final assets = _validAssets(manifest: 'not json');

      await expectLater(
        _repository(_FakeAssetTextSource(assets))
            .loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'malformed_json')
              .having(
                (failure) => failure.message,
                'message',
                startsWith(r'$:'),
              ),
        ),
      );
    });

    test('reports a malformed atlas with its path and original code', () async {
      final assets = _validAssets(walkAtlas: 'not json');

      await expectLater(
        _repository(_FakeAssetTextSource(assets))
            .loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'malformed_json')
              .having(
                (failure) => failure.message,
                'message',
                startsWith('Atlas "$_walkAtlasPath": '),
              ),
        ),
      );
    });
  });

  group('manifest identity', () {
    test(
      'rejects a manifest id that differs from the requested character',
      () async {
        final assets =
            _validAssets(manifest: _manifestJson(id: 'other'));
        final source = _FakeAssetTextSource(assets);

        await expectLater(
          _repository(source).loadCharacterAnimationSet('synthetic'),
          throwsA(
            isA<ContentFailure>()
                .having(
                  (failure) => failure.code,
                  'code',
                  'character_id_mismatch',
                )
                .having(
                  (failure) => failure.message,
                  'message',
                  allOf(
                    contains(_manifestPath),
                    contains('"other"'),
                    contains('"synthetic"'),
                  ),
                ),
          ),
        );
        expect(source.readPaths, <String>[_manifestPath]);
      },
    );
  });

  group('path safety', () {
    test('rejects unsafe character ids before reading anything', () async {
      for (final characterId in <String>[
        '../synthetic',
        'synthetic/child',
        r'synthetic\child',
        '/synthetic',
        'synthetic.json',
        '..',
        '',
      ]) {
        final source = _FakeAssetTextSource(_validAssets());

        await expectLater(
          _repository(source).loadCharacterAnimationSet(characterId),
          throwsA(
            isA<ContentFailure>().having(
              (failure) => failure.code,
              'code',
              'invalid_character_id',
            ),
          ),
          reason: characterId,
        );
        expect(source.readPaths, isEmpty, reason: characterId);
      }
    });

    test(
      'rejects atlas paths outside the asset root before reading them',
      () async {
        for (final atlasPath in <String>[
          'images/walk.json',
          'Assets/walk.json',
          'assets/characters/',
        ]) {
          final assets = _validAssets(
            manifest: _manifestJson(walkAtlas: atlasPath),
          );
          final source = _FakeAssetTextSource(assets);

          await expectLater(
            _repository(source).loadCharacterAnimationSet('synthetic'),
            throwsA(
              isA<ContentFailure>()
                  .having(
                    (failure) => failure.code,
                    'code',
                    'invalid_asset_path',
                  )
                  .having(
                    (failure) => failure.message,
                    'message',
                    contains(atlasPath),
                  ),
            ),
            reason: atlasPath,
          );
          expect(source.readPaths, <String>[_manifestPath], reason: atlasPath);
        }
      },
    );
  });

  group('frame references', () {
    test('rejects a frame missing from its atlas', () async {
      final assets = _validAssets(
        manifest: _manifestJson(walkFrames: <Object?>['walk 0', 'missing']),
      );

      await expectLater(
        _repository(_FakeAssetTextSource(assets))
            .loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having(
                (failure) => failure.code,
                'code',
                'invalid_frame_reference',
              )
              .having(
                (failure) => failure.message,
                'message',
                allOf(
                  contains(_manifestPath),
                  contains('walk_down'),
                  contains(_walkAtlasPath),
                ),
              ),
        ),
      );
    });
  });
}
