import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/serialization/character_animation_manifest_json_codec.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource(this._assets);

  final Map<String, String> _assets;

  @override
  Future<String> readText(String assetPath) async {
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

// Mixed path that the updated rule rejects: a forward-slash directory followed
// by a backslash segment.
const String _mixedAtlasPath = 'assets/foo\\bar.json';

void main() {
  group('source backslash rejection (regression)', () {
    test('asset character animation repository rejects a single backslash in a forward-slash path', () async {
      final source = _FakeAssetTextSource({
        'assets/game_data/characters/synthetic.json': jsonEncode({
          'schemaVersion': 1,
          'id': 'synthetic',
          'requirements': {
            'bodyStates': [
              {'state': 'walk', 'facings': ['down']},
            ],
            'reactions': [],
            'portraits': ['normal'],
          },
          'bodyAnimations': [
            {
              'id': 'walk_down',
              'state': 'walk',
              'facing': 'down',
              'atlas': _mixedAtlasPath,
              'frames': ['a'],
              'loop': true,
            },
          ],
          'reactions': [],
          'portraits': [
            {'id': 'normal', 'atlas': 'assets/images/portrait.json', 'frame': 'p'},
          ],
        }),
        _mixedAtlasPath: jsonEncode({
          'frames': {
            'a': {
              'frame': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'rotated': false,
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'sourceSize': {'w': 16, 'h': 16},
              'duration': 100,
            },
          },
          'meta': {
            'format': 'RGBA8888',
            'size': {'w': 16, 'h': 16},
          },
        }),
        'assets/images/portrait.json': jsonEncode({
          'frames': {
            'p': {
              'frame': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'rotated': false,
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'sourceSize': {'w': 16, 'h': 16},
              'duration': 100,
            },
          },
          'meta': {
            'format': 'RGBA8888',
            'size': {'w': 16, 'h': 16},
          },
        }),
      });
      await expectLater(
        AssetCharacterAnimationRepository(textSource: source)
            .loadCharacterAnimationSet('synthetic'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'invalid_asset_path')
              .having(
                (failure) => failure.message,
                'message',
                contains(_mixedAtlasPath),
              ),
        ),
      );
    });

    test('manifest codec rejects a single backslash in a forward-slash path', () async {
      const codec = CharacterAnimationManifestJsonCodec();
      final json = {
        'schemaVersion': 1,
        'id': 'synthetic',
        'requirements': {
          'bodyStates': [
            {'state': 'walk', 'facings': ['down']},
          ],
          'reactions': [],
          'portraits': ['normal'],
        },
        'bodyAnimations': [
          {
            'id': 'walk_down',
            'state': 'walk',
            'facing': 'down',
            'atlas': _mixedAtlasPath,
            'frames': ['a'],
            'loop': true,
          },
        ],
        'reactions': [],
        'portraits': [
          {'id': 'normal', 'atlas': 'assets/images/portrait.json', 'frame': 'p'},
        ],
      };
      await expectLater(
        () => codec.decode(jsonEncode(json)),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'invalid_value')
              .having(
                (failure) => failure.message,
                'message',
                contains(_mixedAtlasPath),
              ),
        ),
      );
    });

    test('two-backslash Windows path is still rejected by both', () async {
      const codec = CharacterAnimationManifestJsonCodec();
      final json = {
        'schemaVersion': 1,
        'id': 'synthetic',
        'requirements': {
          'bodyStates': [
            {'state': 'walk', 'facings': ['down']},
          ],
          'reactions': [],
          'portraits': ['normal'],
        },
        'bodyAnimations': [
          {
            'id': 'walk_down',
            'state': 'walk',
            'facing': 'down',
            'atlas': 'assets\\foo\\bar.json',
            'frames': ['a'],
            'loop': true,
          },
        ],
        'reactions': [],
        'portraits': [],
      };
      await expectLater(
        () => codec.decode(jsonEncode(json)),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'invalid_value'),
        ),
      );
    });

    test('valid forward-slash paths continue to pass', () async {
      final source = _FakeAssetTextSource({
        'assets/game_data/characters/synthetic.json': jsonEncode({
          'schemaVersion': 1,
          'id': 'synthetic',
          'requirements': {
            'bodyStates': [
              {'state': 'walk', 'facings': ['down']},
            ],
            'reactions': [],
            'portraits': ['normal'],
          },
          'bodyAnimations': [
            {
              'id': 'walk_down',
              'state': 'walk',
              'facing': 'down',
              'atlas': 'assets/images/characters/synthetic/walk.json',
              'frames': ['a'],
              'loop': true,
            },
          ],
          'reactions': [],
          'portraits': [
            {'id': 'normal', 'atlas': 'assets/images/portrait.json', 'frame': 'p'},
          ],
        }),
        'assets/images/characters/synthetic/walk.json': jsonEncode({
          'frames': {
            'a': {
              'frame': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'rotated': false,
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'sourceSize': {'w': 16, 'h': 16},
              'duration': 100,
            },
          },
          'meta': {'format': 'RGBA8888', 'size': {'w': 16, 'h': 16}},
        }),
        'assets/images/portrait.json': jsonEncode({
          'frames': {
            'p': {
              'frame': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'rotated': false,
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': 16, 'h': 16},
              'sourceSize': {'w': 16, 'h': 16},
              'duration': 100,
            },
          },
          'meta': {'format': 'RGBA8888', 'size': {'w': 16, 'h': 16}},
        }),
      });
      final set = await AssetCharacterAnimationRepository(textSource: source)
          .loadCharacterAnimationSet('synthetic');
      expect(set.characterId, 'synthetic');
      expect(
          set.atlases.containsKey('assets/images/characters/synthetic/walk.json'),
          isTrue);
    });
  });
}
