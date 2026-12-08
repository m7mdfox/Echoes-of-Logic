import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('turin flame animation real assets', () {
    test('builds all body animations, reactions, portraits', () async {
      final animationRepo = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final animationSet = await animationRepo.loadCharacterAnimationSet(
        'turin',
      );

      final imageRepo = AssetCharacterImageRepository(
        byteSource: RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );
      final imageSet = await imageRepo.loadImageSet(animationSet);

      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );

      // Body animations count.
      expect(animationSet.bodyAnimations.length, 8);

      // Build each and verify frame order/durations/image refs.
      for (final body in animationSet.bodyAnimations) {
        final anim = resources.bodyAnimation(body.state, facing: body.facing);
        expect(anim, isNotNull);
        expect(anim!.frames.length, body.frameKeys.length);
        expect(anim.loop, body.loop);

        final atlas = animationSet.atlasFor(body.atlasPath);
        final image = imageSet.imageFor(body.atlasPath);
        for (var i = 0; i < body.frameKeys.length; i++) {
          final key = body.frameKeys[i];
          final frame = atlas.frame(key)!;
          expect(
            anim.frames[i].stepTime,
            closeTo(frame.durationMs / 1000.0, 1e-9),
          );
          expect(identical(anim.frames[i].sprite.image, image), isTrue);
          expect(anim.frames[i].sprite.src.left, frame.left.toDouble());
          expect(anim.frames[i].sprite.src.top, frame.top.toDouble());
          expect(anim.frames[i].sprite.src.width, frame.width.toDouble());
          expect(anim.frames[i].sprite.src.height, frame.height.toDouble());
        }
      }

      // Reactions.
      expect(animationSet.reactions.length, 2);
      for (final reaction in animationSet.reactions) {
        final anim = resources.reaction(reaction.id);
        expect(anim, isNotNull);
        expect(anim!.frames.length, reaction.frameKeys.length);
        expect(anim.loop, isFalse);
        final atlas = animationSet.atlasFor(reaction.atlasPath);
        final image = imageSet.imageFor(reaction.atlasPath);
        for (var i = 0; i < reaction.frameKeys.length; i++) {
          final key = reaction.frameKeys[i];
          final frame = atlas.frame(key)!;
          expect(
            anim.frames[i].stepTime,
            closeTo(frame.durationMs / 1000.0, 1e-9),
          );
          expect(identical(anim.frames[i].sprite.image, image), isTrue);
        }
      }

      // Portraits.
      expect(animationSet.portraits.length, 6);
      for (final portrait in animationSet.portraits) {
        final sprite = resources.portrait(portrait.id);
        expect(sprite, isNotNull);
        final atlas = animationSet.atlasFor(portrait.atlasPath);
        final image = imageSet.imageFor(portrait.atlasPath);
        final frame = atlas.frame(portrait.frameKey)!;
        expect(identical(sprite!.image, image), isTrue);
        expect(sprite.src.left, frame.left.toDouble());
        expect(sprite.src.top, frame.top.toDouble());
        expect(sprite.src.width, frame.width.toDouble());
        expect(sprite.src.height, frame.height.toDouble());
      }

      resources.dispose();
    });
  });

  group('protagonist flame animation real assets', () {
    test('builds all body animations', () async {
      final animationRepo = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final animationSet = await animationRepo.loadCharacterAnimationSet(
        'protagonist',
      );

      final imageRepo = AssetCharacterImageRepository(
        byteSource: RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );
      final imageSet = await imageRepo.loadImageSet(animationSet);

      final resources = CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );

      expect(animationSet.bodyAnimations.length, 11);
      for (final body in animationSet.bodyAnimations) {
        final anim = resources.bodyAnimation(body.state, facing: body.facing);
        expect(anim, isNotNull);
        expect(anim!.frames.length, body.frameKeys.length);
        final atlas = animationSet.atlasFor(body.atlasPath);
        final image = imageSet.imageFor(body.atlasPath);
        for (var i = 0; i < body.frameKeys.length; i++) {
          final key = body.frameKeys[i];
          final frame = atlas.frame(key)!;
          expect(
            anim.frames[i].stepTime,
            closeTo(frame.durationMs / 1000.0, 1e-9),
          );
          expect(identical(anim.frames[i].sprite.image, image), isTrue);
        }
      }

      resources.dispose();
    });
  });
}
