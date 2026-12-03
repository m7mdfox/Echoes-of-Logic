import 'dart:ui' as ui;

import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_body_animation.dart';
import 'package:echoes_of_logic/features/characters/domain/character_portrait.dart';
import 'package:echoes_of_logic/features/characters/domain/character_reaction.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';
import 'package:flame/components.dart' show Vector2;
import 'package:flame/sprite.dart';

/// Stateless, non-owning factory that builds Flame sprite and animation objects
/// from character metadata and decoded images.
///
/// This adapter never decodes, copies, rasterizes or disposes images. Every
/// [Sprite] and [SpriteAnimation] it produces references the shared [ui.Image]
/// instances owned by [CharacterImageSet].
final class FlameCharacterAnimationAdapter {
  const FlameCharacterAnimationAdapter();

  /// Builds a looping or one-shot body animation from [bodyAnimation].
  ///
  /// Frame order, rectangles and durations come from the manifest and atlas
  /// metadata; image identity is preserved from [imageSet].
  SpriteAnimation buildBodyAnimation(
    CharacterBodyAnimation bodyAnimation,
    CharacterAnimationSet animationSet,
    CharacterImageSet imageSet,
  ) {
    _ensureImageSetUsable(imageSet);
    final atlasPath = bodyAnimation.atlasPath;
    final atlas = animationSet.atlasFor(atlasPath);
    final image = imageSet.imageFor(atlasPath);

    if (bodyAnimation.frameKeys.isEmpty) {
      throw ArgumentError.value(
        bodyAnimation.frameKeys,
        'frameKeys',
        'must not be empty',
      );
    }

    final frames = <SpriteAnimationFrame>[];
    for (final key in bodyAnimation.frameKeys) {
      if (key.trim().isEmpty) {
        throw ArgumentError.value(key, 'frameKeys', 'must not be blank');
      }
      final frame = atlas.frame(key);
      if (frame == null) {
        throw ArgumentError.value(
          key,
          'frameKeys',
          'missing frame key "$key" in atlas "$atlasPath"',
        );
      }
      frames.add(
        SpriteAnimationFrame(
          Sprite(
            image,
            srcPosition: Vector2(frame.left.toDouble(), frame.top.toDouble()),
            srcSize: Vector2(frame.width.toDouble(), frame.height.toDouble()),
          ),
          frame.durationMs / 1000.0,
        ),
      );
    }

    return SpriteAnimation(frames, loop: bodyAnimation.loop);
  }

  /// Builds a one-shot reaction animation from [reaction].
  SpriteAnimation buildReaction(
    CharacterReaction reaction,
    CharacterAnimationSet animationSet,
    CharacterImageSet imageSet,
  ) {
    _ensureImageSetUsable(imageSet);
    final atlasPath = reaction.atlasPath;
    final atlas = animationSet.atlasFor(atlasPath);
    final image = imageSet.imageFor(atlasPath);

    if (reaction.frameKeys.isEmpty) {
      throw ArgumentError.value(
        reaction.frameKeys,
        'frameKeys',
        'must not be empty',
      );
    }

    final frames = <SpriteAnimationFrame>[];
    for (final key in reaction.frameKeys) {
      if (key.trim().isEmpty) {
        throw ArgumentError.value(key, 'frameKeys', 'must not be blank');
      }
      final frame = atlas.frame(key);
      if (frame == null) {
        throw ArgumentError.value(
          key,
          'frameKeys',
          'missing frame key "$key" in atlas "$atlasPath"',
        );
      }
      frames.add(
        SpriteAnimationFrame(
          Sprite(
            image,
            srcPosition: Vector2(frame.left.toDouble(), frame.top.toDouble()),
            srcSize: Vector2(frame.width.toDouble(), frame.height.toDouble()),
          ),
          frame.durationMs / 1000.0,
        ),
      );
    }

    return SpriteAnimation(frames, loop: false);
  }

  /// Builds a static portrait sprite from [portrait].
  Sprite buildPortrait(
    CharacterPortrait portrait,
    CharacterAnimationSet animationSet,
    CharacterImageSet imageSet,
  ) {
    _ensureImageSetUsable(imageSet);
    final atlasPath = portrait.atlasPath;
    final atlas = animationSet.atlasFor(atlasPath);
    final image = imageSet.imageFor(atlasPath);

    final frame = atlas.frame(portrait.frameKey);
    if (frame == null) {
      throw ArgumentError.value(
        portrait.frameKey,
        'frameKey',
        'missing frame key "${portrait.frameKey}" in atlas "$atlasPath"',
      );
    }

    return Sprite(
      image,
      srcPosition: Vector2(frame.left.toDouble(), frame.top.toDouble()),
      srcSize: Vector2(frame.width.toDouble(), frame.height.toDouble()),
    );
  }

  void _ensureImageSetUsable(CharacterImageSet imageSet) {
    if (imageSet.isDisposed) {
      throw StateError('CharacterImageSet has been disposed.');
    }
  }
}
