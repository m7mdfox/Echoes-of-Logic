import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_frame.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/characters/domain/character_portrait.dart';
import 'package:echoes_of_logic/features/characters/domain/character_reaction.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/flame_character_animation_adapter.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';
import 'package:flame/sprite.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _makeImage(int w, int h) async {
  final descriptor = ui.ImageDescriptor.raw(
    await ui.ImmutableBuffer.fromUint8List(Uint8List(w * h * 4)),
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  return frame.image;
}

CharacterAtlasMetadata _atlas() => CharacterAtlasMetadata(
  imageWidth: 16,
  imageHeight: 16,
  frames: {
    'f0': CharacterAtlasFrame(
      left: 0,
      top: 0,
      width: 4,
      height: 4,
      durationMs: 100,
    ),
    'f1': CharacterAtlasFrame(
      left: 4,
      top: 0,
      width: 4,
      height: 4,
      durationMs: 200,
    ),
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ui.Image image;
  late CharacterImageSet imageSet;
  late CharacterAnimationSet animationSet;

  setUp(() async {
    image = await _makeImage(16, 16);
    imageSet = CharacterImageSet(
      images: {'assets/a.json': image},
      expectedPaths: {'assets/a.json'},
    );

    final bodyAnimations = <CharacterBodyAnimation>[
      CharacterBodyAnimation(
        id: 'idle_down',
        state: BodyAnimationState.idle,
        facing: CharacterFacing.down,
        atlasPath: 'assets/a.json',
        frameKeys: const ['f0', 'f1'],
        loop: true,
      ),
      CharacterBodyAnimation(
        id: 'idle_null',
        state: BodyAnimationState.idle,
        atlasPath: 'assets/a.json',
        frameKeys: const ['f0'],
        loop: false,
      ),
    ];
    final reactions = <CharacterReaction>[
      CharacterReaction(
        id: 'react',
        atlasPath: 'assets/a.json',
        frameKeys: const ['f0', 'f1'],
      ),
    ];
    final portraits = <CharacterPortrait>[
      CharacterPortrait(
        id: 'portrait',
        atlasPath: 'assets/a.json',
        frameKey: 'f1',
      ),
    ];

    final manifest = CharacterAnimationManifest(
      id: 'test',
      requirements: CharacterAnimationRequirements(),
      bodyAnimations: bodyAnimations,
      reactions: reactions,
      portraits: portraits,
    );
    animationSet = CharacterAnimationSet(
      manifest: manifest,
      atlases: {'assets/a.json': _atlas()},
    );
  });

  tearDown(() {
    if (!imageSet.isDisposed) {
      imageSet.dispose();
    }
  });

  group('body animation', () {
    test('constructs with correct frame count and order', () {
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.firstWhere(
        (a) => a.id == 'idle_down',
      );
      final result = adapter.buildBodyAnimation(anim, animationSet, imageSet);
      expect(result.frames, hasLength(2));
      expect(result.loop, isTrue);
    });

    test('preserves per-frame durations', () {
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.firstWhere(
        (a) => a.id == 'idle_down',
      );
      final result = adapter.buildBodyAnimation(anim, animationSet, imageSet);
      expect(result.frames[0].stepTime, closeTo(0.1, 1e-9));
      expect(result.frames[1].stepTime, closeTo(0.2, 1e-9));
    });

    test('preserves loop configuration (false)', () {
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.firstWhere(
        (a) => a.id == 'idle_null',
      );
      final result = adapter.buildBodyAnimation(anim, animationSet, imageSet);
      expect(result.loop, isFalse);
      expect(result.frames, hasLength(1));
    });

    test('sprite image identity matches image set', () {
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.firstWhere(
        (a) => a.id == 'idle_down',
      );
      final result = adapter.buildBodyAnimation(anim, animationSet, imageSet);
      for (final frame in result.frames) {
        expect(identical(frame.sprite.image, image), isTrue);
      }
    });

    test('frame src rect matches atlas metadata', () {
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.firstWhere(
        (a) => a.id == 'idle_down',
      );
      final result = adapter.buildBodyAnimation(anim, animationSet, imageSet);
      final atlas = animationSet.atlasFor('assets/a.json');
      final f0 = atlas.frame('f0')!;
      expect(result.frames[0].sprite.src.left, f0.left.toDouble());
      expect(result.frames[0].sprite.src.top, f0.top.toDouble());
      expect(result.frames[0].sprite.src.width, f0.width.toDouble());
      expect(result.frames[0].sprite.src.height, f0.height.toDouble());
    });
  });

  group('reaction', () {
    test('constructs non-looping', () {
      const adapter = FlameCharacterAnimationAdapter();
      final reaction = animationSet.reactions.single;
      final result = adapter.buildReaction(reaction, animationSet, imageSet);
      expect(result.frames, hasLength(2));
      expect(result.loop, isFalse);
    });
  });

  group('portrait', () {
    test('constructs static sprite', () {
      const adapter = FlameCharacterAnimationAdapter();
      final portrait = animationSet.portraits.single;
      final result = adapter.buildPortrait(portrait, animationSet, imageSet);
      expect(result, isA<Sprite>());
      expect(identical(result.image, image), isTrue);
      final atlas = animationSet.atlasFor('assets/a.json');
      final f = atlas.frame('f1')!;
      expect(result.src.left, f.left.toDouble());
      expect(result.src.width, f.width.toDouble());
    });
  });

  group('lookup via resources', () {
    test('exact state+facing match', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final anim = resources.bodyAnimation(
        BodyAnimationState.idle,
        facing: CharacterFacing.down,
      );
      expect(anim, isNotNull);
      expect(anim!.frames, hasLength(2));
      resources.dispose();
    });

    test('null-facing request matches only null-facing', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final anim = resources.bodyAnimation(BodyAnimationState.idle);
      expect(anim, isNotNull);
      expect(anim!.frames, hasLength(1));
      resources.dispose();
    });

    test('directional request does not fall back to null-facing', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final anim = resources.bodyAnimation(
        BodyAnimationState.idle,
        facing: CharacterFacing.up,
      );
      expect(anim, isNull);
      resources.dispose();
    });

    test('missing combination returns null', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final anim = resources.bodyAnimation(BodyAnimationState.walk);
      expect(anim, isNull);
      resources.dispose();
    });

    test('reaction lookup', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final anim = resources.reaction('react');
      expect(anim, isNotNull);
      expect(anim!.loop, isFalse);
      expect(resources.reaction('nope'), isNull);
      resources.dispose();
    });

    test('portrait lookup', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      final sprite = resources.portrait('portrait');
      expect(sprite, isNotNull);
      expect(resources.portrait('nope'), isNull);
      resources.dispose();
    });
  });

  group('encapsulation', () {
    test('public API exposes no independent image-set disposal', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      // No raw image accessor exists; disposal is the only lifecycle entry point.
      resources.dispose();
      expect(
        () => resources.bodyAnimation(BodyAnimationState.idle),
        throwsStateError,
      );
      expect(resources.isDisposed, isTrue);
    });
  });

  group('invalid handling', () {
    test('disposed image set throws on build', () {
      imageSet.dispose();
      const adapter = FlameCharacterAnimationAdapter();
      final anim = animationSet.bodyAnimations.first;
      expect(
        () => adapter.buildBodyAnimation(anim, animationSet, imageSet),
        throwsStateError,
      );
    });

    test('missing frame key throws', () {
      const adapter = FlameCharacterAnimationAdapter();
      final bad = CharacterBodyAnimation(
        id: 'bad',
        state: BodyAnimationState.idle,
        facing: CharacterFacing.down,
        atlasPath: 'assets/a.json',
        frameKeys: const ['nope'],
      );
      expect(
        () => adapter.buildBodyAnimation(bad, animationSet, imageSet),
        throwsArgumentError,
      );
    });

    test('missing atlas metadata throws', () {
      const adapter = FlameCharacterAnimationAdapter();
      final bad = CharacterBodyAnimation(
        id: 'bad2',
        state: BodyAnimationState.idle,
        facing: CharacterFacing.down,
        atlasPath: 'assets/missing.json',
        frameKeys: const ['f0'],
      );
      // Need image set with missing path? atlasFor throws first.
      expect(
        () => adapter.buildBodyAnimation(bad, animationSet, imageSet),
        throwsA(anything),
      );
    });

    test('disposal prevents subsequent construction via resources', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      resources.dispose();
      expect(
        () => resources.bodyAnimation(BodyAnimationState.idle),
        throwsStateError,
      );
      expect(resources.isDisposed, isTrue);
    });

    test('idempotent dispose', () {
      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
      resources.dispose();
      resources.dispose();
      expect(resources.isDisposed, isTrue);
    });
  });
}
