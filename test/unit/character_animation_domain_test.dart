import 'package:echoes_of_logic/features/characters/domain/body_animation_requirement.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_validator.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_frame.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/characters/domain/character_portrait.dart';
import 'package:echoes_of_logic/features/characters/domain/character_reaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CharacterBodyAnimation bodyAnimation({
    String id = 'walk_down',
    BodyAnimationState state = BodyAnimationState.walk,
    CharacterFacing? facing = CharacterFacing.down,
    String atlasPath = 'atlas.json',
    List<String> frameKeys = const <String>['a', 'b'],
  }) => CharacterBodyAnimation(
    id: id,
    state: state,
    facing: facing,
    atlasPath: atlasPath,
    frameKeys: frameKeys,
  );

  CharacterAtlasMetadata atlas({List<String> frameKeys = const ['a', 'b']}) =>
      CharacterAtlasMetadata(
        imageWidth: 64,
        imageHeight: 32,
        frames: <String, CharacterAtlasFrame>{
          for (var index = 0; index < frameKeys.length; index++)
            frameKeys[index]: CharacterAtlasFrame(
              left: index * 16,
              top: 0,
              width: 16,
              height: 16,
              durationMs: 100,
            ),
        },
      );

  group('animation identifiers', () {
    test('accepts known and extended lowercase snake_case values', () {
      expect(BodyAnimationState.idle.value, 'idle');
      expect(BodyAnimationState.walk, BodyAnimationState('walk'));
      expect(BodyAnimationState('swim_underwater').value, 'swim_underwater');
      expect(CharacterFacing.up.value, 'up');
      expect(CharacterFacing('north_west'), CharacterFacing('north_west'));
    });

    test('rejects values outside the snake_case vocabulary', () {
      for (final value in <String>['', 'Walk', 'walk Down', '1walk', 'walk-']) {
        expect(
          () => BodyAnimationState(value),
          throwsArgumentError,
          reason: value,
        );
        expect(
          () => CharacterFacing(value),
          throwsArgumentError,
          reason: value,
        );
      }
    });

    test('states with the same value are equal and hash alike', () {
      expect(BodyAnimationState('run'), BodyAnimationState('run'));
      expect(
        BodyAnimationState('run').hashCode,
        BodyAnimationState('run').hashCode,
      );
      expect(BodyAnimationState('run'), isNot(BodyAnimationState('walk')));
    });
  });

  group('atlas metadata', () {
    test('exposes unmodifiable frame metadata', () {
      final metadata = atlas();

      expect(metadata.imageWidth, 64);
      expect(metadata.frameKeys, <String>['a', 'b']);
      expect(metadata.frame('a')?.right, 16);
      expect(metadata.containsFrame('b'), isTrue);
      expect(metadata.containsFrame('missing'), isFalse);
      expect(() => metadata.frameKeys.add('c'), throwsUnsupportedError);
    });

    test('rejects invalid frame rectangles and non-positive image sizes', () {
      expect(
        () => CharacterAtlasFrame(
          left: -1,
          top: 0,
          width: 8,
          height: 8,
          durationMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAtlasFrame(
          left: 0,
          top: 0,
          width: 0,
          height: 8,
          durationMs: 100,
        ),
        throwsArgumentError,
      );
      for (final duration in <int>[0, -1]) {
        expect(
          () => CharacterAtlasFrame(
            left: 0,
            top: 0,
            width: 8,
            height: 8,
            durationMs: duration,
          ),
          throwsArgumentError,
          reason: 'durationMs $duration',
        );
      }
      expect(
        () => CharacterAtlasMetadata(
          imageWidth: 0,
          imageHeight: 8,
          frames: <String, CharacterAtlasFrame>{'a': _frame()},
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty atlases and frames outside the atlas image', () {
      expect(
        () => CharacterAtlasMetadata(
          imageWidth: 64,
          imageHeight: 64,
          frames: const <String, CharacterAtlasFrame>{},
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAtlasMetadata(
          imageWidth: 16,
          imageHeight: 16,
          frames: <String, CharacterAtlasFrame>{
            'a': CharacterAtlasFrame(
              left: 8,
              top: 0,
              width: 16,
              height: 16,
              durationMs: 100,
            ),
          },
        ),
        throwsArgumentError,
      );
    });
  });

  group('animation types', () {
    test('body animations keep explicit frame order without a facing', () {
      final animation = CharacterBodyAnimation(
        id: 'charge',
        state: BodyAnimationState('charge'),
        atlasPath: 'charge.json',
        frameKeys: const <String>['second', 'first'],
        loop: false,
      );

      expect(animation.facing, isNull);
      expect(animation.frameKeys, <String>['second', 'first']);
      expect(animation.loop, isFalse);
      expect(() => animation.frameKeys.add('third'), throwsUnsupportedError);
    });

    test('animations reject blank ids, blank atlas paths and empty frames', () {
      expect(() => bodyAnimation(id: '   '), throwsArgumentError);
      expect(() => bodyAnimation(atlasPath: ''), throwsArgumentError);
      expect(
        () => bodyAnimation(frameKeys: const <String>[]),
        throwsArgumentError,
      );
      expect(
        () => bodyAnimation(frameKeys: const <String>['a', ' ']),
        throwsArgumentError,
      );
      expect(
        () => CharacterReaction(
          id: 'r',
          atlasPath: 'a.json',
          frameKeys: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterPortrait(id: 'p', atlasPath: 'a.json', frameKey: ''),
        throwsArgumentError,
      );
    });
  });

  group('manifest invariants', () {
    test('accepts coverage above the declared minimum', () {
      final manifest = CharacterAnimationManifest(
        id: 'synthetic',
        requirements: CharacterAnimationRequirements(
          bodyRequirements: <BodyAnimationRequirement>[
            BodyAnimationRequirement(
              state: BodyAnimationState.idle,
              facings: const <CharacterFacing>[CharacterFacing.down],
            ),
          ],
          portraits: const <String>['normal'],
        ),
        bodyAnimations: <CharacterBodyAnimation>[
          bodyAnimation(id: 'idle_down', state: BodyAnimationState.idle),
          bodyAnimation(id: 'walk_down', frameKeys: const <String>['a']),
        ],
        portraits: <CharacterPortrait>[
          CharacterPortrait(
            id: 'normal',
            atlasPath: 'portrait.json',
            frameKey: 'normal',
          ),
          CharacterPortrait(
            id: 'happy',
            atlasPath: 'portrait.json',
            frameKey: 'happy',
          ),
        ],
      );

      expect(manifest.id, 'synthetic');
      expect(manifest.bodyAnimations, hasLength(2));
      expect(manifest.portraits, hasLength(2));
      expect(manifest.reactions, isEmpty);
      expect(() => manifest.bodyAnimations.clear(), throwsUnsupportedError);
    });

    test('rejects missing required coverage', () {
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(
            bodyRequirements: <BodyAnimationRequirement>[
              BodyAnimationRequirement(state: BodyAnimationState.walk),
            ],
          ),
          bodyAnimations: <CharacterBodyAnimation>[
            bodyAnimation(id: 'idle_down', state: BodyAnimationState.idle),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(
            reactions: const <String>['charge'],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(
            portraits: const <String>['normal'],
          ),
        ),
        throwsArgumentError,
      );
    });

    test('accepts extra facings beyond the required directions', () {
      final manifest = CharacterAnimationManifest(
        id: 'synthetic',
        requirements: CharacterAnimationRequirements(
          bodyRequirements: <BodyAnimationRequirement>[
            BodyAnimationRequirement(
              state: BodyAnimationState.walk,
              facings: const <CharacterFacing>[
                CharacterFacing.down,
                CharacterFacing.up,
              ],
            ),
          ],
        ),
        bodyAnimations: <CharacterBodyAnimation>[
          bodyAnimation(id: 'walk_down', facing: CharacterFacing.down),
          bodyAnimation(id: 'walk_up', facing: CharacterFacing.up),
          bodyAnimation(id: 'walk_left', facing: CharacterFacing.left),
          bodyAnimation(
            id: 'run_down',
            state: BodyAnimationState('run'),
            facing: CharacterFacing.down,
          ),
        ],
      );

      expect(manifest.bodyAnimations, hasLength(4));
    });

    test('rejects a required direction that has no animation', () {
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(
            bodyRequirements: <BodyAnimationRequirement>[
              BodyAnimationRequirement(
                state: BodyAnimationState.walk,
                facings: const <CharacterFacing>[
                  CharacterFacing.down,
                  CharacterFacing.left,
                ],
              ),
            ],
          ),
          bodyAnimations: <CharacterBodyAnimation>[
            bodyAnimation(id: 'walk_down', facing: CharacterFacing.down),
            bodyAnimation(id: 'walk_up', facing: CharacterFacing.up),
          ],
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.name,
            'name',
            'requirements',
          ),
        ),
      );
    });

    test('rejects duplicate state requirements', () {
      expect(
        () => CharacterAnimationRequirements(
          bodyRequirements: <BodyAnimationRequirement>[
            BodyAnimationRequirement(state: BodyAnimationState.walk),
            BodyAnimationRequirement(
              state: BodyAnimationState.walk,
              facings: const <CharacterFacing>[CharacterFacing.down],
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicate ids and duplicate state/facing pairs', () {
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(),
          bodyAnimations: <CharacterBodyAnimation>[
            bodyAnimation(),
            bodyAnimation(frameKeys: const <String>['c']),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(),
          bodyAnimations: <CharacterBodyAnimation>[
            bodyAnimation(id: 'walk_down'),
            bodyAnimation(id: 'walk_down_again'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAnimationManifest(
          id: 'synthetic',
          requirements: CharacterAnimationRequirements(),
          portraits: <CharacterPortrait>[
            CharacterPortrait(id: 'normal', atlasPath: 'p.json', frameKey: 'a'),
            CharacterPortrait(id: 'normal', atlasPath: 'p.json', frameKey: 'b'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => CharacterAnimationManifest(
          id: '  ',
          requirements: CharacterAnimationRequirements(),
        ),
        throwsArgumentError,
      );
    });
  });

  group('cross-validation', () {
    const validator = CharacterAnimationValidator();

    CharacterAnimationManifest manifest({
      List<CharacterBodyAnimation> bodyAnimations =
          const <CharacterBodyAnimation>[],
      List<CharacterReaction> reactions = const <CharacterReaction>[],
      List<CharacterPortrait> portraits = const <CharacterPortrait>[],
    }) => CharacterAnimationManifest(
      id: 'synthetic',
      requirements: CharacterAnimationRequirements(),
      bodyAnimations: bodyAnimations,
      reactions: reactions,
      portraits: portraits,
    );

    test('accepts frame references present in the provided atlases', () {
      expect(
        () => validator.validate(
          manifest: manifest(
            bodyAnimations: <CharacterBodyAnimation>[
              bodyAnimation(atlasPath: 'atlas.json'),
            ],
            reactions: <CharacterReaction>[
              CharacterReaction(
                id: 'charge',
                atlasPath: 'reaction.json',
                frameKeys: const <String>['a'],
              ),
            ],
            portraits: <CharacterPortrait>[
              CharacterPortrait(
                id: 'normal',
                atlasPath: 'atlas.json',
                frameKey: 'a',
              ),
            ],
          ),
          atlases: <String, CharacterAtlasMetadata>{
            'atlas.json': atlas(),
            'reaction.json': atlas(frameKeys: const <String>['a']),
          },
        ),
        returnsNormally,
      );
    });

    test('rejects a missing atlas', () {
      expect(
        () => validator.validate(
          manifest: manifest(
            bodyAnimations: <CharacterBodyAnimation>[
              bodyAnimation(atlasPath: 'missing.json'),
            ],
          ),
          atlases: <String, CharacterAtlasMetadata>{'atlas.json': atlas()},
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.name,
            'name',
            'atlasPath',
          ),
        ),
      );
    });

    test('rejects a frame key missing from its atlas', () {
      expect(
        () => validator.validate(
          manifest: manifest(
            bodyAnimations: <CharacterBodyAnimation>[
              bodyAnimation(frameKeys: const <String>['a', 'missing']),
            ],
          ),
          atlases: <String, CharacterAtlasMetadata>{'atlas.json': atlas()},
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.name,
            'name',
            'frameKeys',
          ),
        ),
      );
    });
  });
}

CharacterAtlasFrame _frame() =>
    CharacterAtlasFrame(left: 0, top: 0, width: 8, height: 8, durationMs: 100);
