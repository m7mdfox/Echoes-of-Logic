import 'character_animation_resources.dart';

/// Loads a character's runtime animation resources for the game.
///
/// Contract:
/// - The caller owns every returned [CharacterAnimationResources] and must
///   release it with [CharacterAnimationResources.dispose] unless ownership is
///   handed to a component or game that documents that it disposes them.
/// - On failure the loader disposes anything it created before rethrowing, so a
///   failed call never leaks decoded images.
/// - The loader never caches: every call performs a fresh load and returns a
///   new instance.
abstract interface class CharacterAnimationResourcesLoader {
  /// Loads a character's animation metadata and decoded images by [characterId].
  ///
  /// Throws a `ContentFailure` when content cannot be read, decoded or
  /// validated. The same mechanism is used for every character (protagonist,
  /// Turin, ...); there is no character-specific loader.
  Future<CharacterAnimationResources> loadCharacter(String characterId);
}
