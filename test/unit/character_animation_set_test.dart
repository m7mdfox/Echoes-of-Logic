import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_frame.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:flutter_test/flutter_test.dart';

const String _atlasPath = 'assets/images/characters/synthetic/walk.json';

CharacterAnimationManifest _manifest() => CharacterAnimationManifest(
  id: 'synthetic',
  requirements: CharacterAnimationRequirements(),
  bodyAnimations: <CharacterBodyAnimation>[
    CharacterBodyAnimation(
      id: 'walk_down',
      state: BodyAnimationState.walk,
      facing: CharacterFacing.down,
      atlasPath: _atlasPath,
      frameKeys: const <String>['a'],
    ),
  ],
);

CharacterAtlasMetadata _atlas() => CharacterAtlasMetadata(
  imageWidth: 16,
  imageHeight: 16,
  frames: <String, CharacterAtlasFrame>{
    'a': CharacterAtlasFrame(
      left: 0,
      top: 0,
      width: 16,
      height: 16,
      durationMs: 100,
    ),
  },
);

void main() {
  group('CharacterAnimationSet', () {
    test('copies atlas metadata defensively', () {
      final atlases = <String, CharacterAtlasMetadata>{_atlasPath: _atlas()};
      final set = CharacterAnimationSet(
        manifest: _manifest(),
        atlases: atlases,
      );

      atlases.clear();

      expect(set.atlases.keys, <String>[_atlasPath]);
      expect(set.atlasFor(_atlasPath).frameKeys, <String>['a']);
    });

    test('exposes read-only collections', () {
      final set = CharacterAnimationSet(
        manifest: _manifest(),
        atlases: <String, CharacterAtlasMetadata>{_atlasPath: _atlas()},
      );

      expect(() => set.atlases.clear(), throwsUnsupportedError);
      expect(() => set.bodyAnimations.clear(), throwsUnsupportedError);
      expect(() => set.reactions.clear(), throwsUnsupportedError);
      expect(() => set.portraits.clear(), throwsUnsupportedError);
      expect(set.characterId, 'synthetic');
    });

    test('rejects a missing referenced atlas', () {
      expect(
        () => CharacterAnimationSet(
          manifest: _manifest(),
          atlases: const <String, CharacterAtlasMetadata>{},
        ),
        throwsA(
          isA<ArgumentError>().having((error) => error.name, 'name', 'atlases'),
        ),
      );
    });

    test('rejects an atlas the manifest does not reference', () {
      expect(
        () => CharacterAnimationSet(
          manifest: _manifest(),
          atlases: <String, CharacterAtlasMetadata>{
            _atlasPath: _atlas(),
            'assets/images/characters/synthetic/extra.json': _atlas(),
          },
        ),
        throwsArgumentError,
      );
    });

    test('atlasFor rejects an atlas outside the set', () {
      final set = CharacterAnimationSet(
        manifest: _manifest(),
        atlases: <String, CharacterAtlasMetadata>{_atlasPath: _atlas()},
      );

      expect(() => set.atlasFor('missing.json'), throwsStateError);
    });
  });
}
