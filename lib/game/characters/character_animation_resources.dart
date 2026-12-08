import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/game/characters/flame_character_animation_adapter.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';
import 'package:flame/sprite.dart';

/// Aggregate of a character's loaded animation metadata, decoded images and the
/// Flame adapter used to build renderable resources.
///
/// Ownership contract:
/// - [CharacterImageSet] remains the actual owner and disposer of decoded
///   images.
/// - [CharacterAnimationResources] owns the lifecycle at the game boundary and
///   delegates disposal to [CharacterImageSet].
/// - The adapter and every [Sprite] / [SpriteAnimation] it produces are
///   non-owning references to the shared images.
///
/// The decoded image set is intentionally not exposed: callers must not dispose
/// images independently. Build resources through [bodyAnimation], [reaction],
/// and [portrait] to access image-backed Flame objects, and call [dispose] to
/// release all owned images.
///
/// Disposal is idempotent. After [dispose], no new resources may be constructed
/// and every lookup throws [StateError]. All components that use resources built
/// from this aggregate must be removed before [dispose] is called, because
/// existing [Sprite] references cannot detect disposal and must not be used
/// afterward.
final class CharacterAnimationResources {
  CharacterAnimationResources({
    required this.animationSet,
    required CharacterImageSet imageSet,
    FlameCharacterAnimationAdapter adapter =
        const FlameCharacterAnimationAdapter(),
  }) : _imageSet = imageSet,
       _adapter = adapter;

  /// The validated animation metadata.
  final CharacterAnimationSet animationSet;

  final CharacterImageSet _imageSet;
  final FlameCharacterAnimationAdapter _adapter;

  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// Builds (or returns) the body animation matching [state] and [facing].
  ///
  /// Null-facing requests match only null-facing animations; directional
  /// requests never fall back to null-facing ones. Missing entries return
  /// `null`. Duplicate or ambiguous matches throw [StateError].
  SpriteAnimation? bodyAnimation(
    BodyAnimationState state, {
    CharacterFacing? facing,
  }) {
    _ensureNotDisposed();
    final matches = animationSet.bodyAnimations
        .where(
          (animation) => animation.state == state && animation.facing == facing,
        )
        .toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    if (matches.length > 1) {
      throw StateError(
        'Ambiguous body animation for state "$state" and facing "$facing".',
      );
    }
    return _adapter.buildBodyAnimation(matches.single, animationSet, _imageSet);
  }

  /// Builds the reaction animation identified by [id], or `null` when absent.
  ///
  /// Duplicate identifiers throw [StateError].
  SpriteAnimation? reaction(String id) {
    _ensureNotDisposed();
    final matches = animationSet.reactions
        .where((reaction) => reaction.id == id)
        .toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    if (matches.length > 1) {
      throw StateError('Ambiguous reaction "$id".');
    }
    return _adapter.buildReaction(matches.single, animationSet, _imageSet);
  }

  /// Builds the portrait sprite identified by [id], or `null` when absent.
  ///
  /// Duplicate identifiers throw [StateError].
  Sprite? portrait(String id) {
    _ensureNotDisposed();
    final matches = animationSet.portraits
        .where((portrait) => portrait.id == id)
        .toList(growable: false);
    if (matches.isEmpty) {
      return null;
    }
    if (matches.length > 1) {
      throw StateError('Ambiguous portrait "$id".');
    }
    return _adapter.buildPortrait(matches.single, animationSet, _imageSet);
  }

  /// A resource view over the same decoded images that never disposes them.
  ///
  /// Lets a cache own one decoded set while each consumer (the overworld
  /// engine, the battle stage) holds something it can dispose without freeing
  /// images another consumer is still drawing.
  CharacterAnimationResources borrow() {
    _ensureNotDisposed();
    return CharacterAnimationResources(
      animationSet: animationSet,
      imageSet: _imageSet.borrow(),
      adapter: _adapter,
    );
  }

  /// Delegates disposal to the owned image set. Idempotent.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _imageSet.dispose();
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('CharacterAnimationResources has been disposed.');
    }
  }
}
