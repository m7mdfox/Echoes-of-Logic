import 'character_animation_set.dart';

/// Loads a character's complete animation metadata.
///
/// The contract lives in the domain layer so callers depend on an abstraction,
/// not on assets, JSON or the file system. Implementations resolve asset paths,
/// decode manifests and atlases, cross-validate frame references and translate
/// missing or invalid content into a typed `ContentFailure`.
abstract interface class CharacterAnimationRepository {
  /// Returns the validated animation set for [characterId], or throws a
  /// `ContentFailure` when the character's content is missing or invalid.
  Future<CharacterAnimationSet> loadCharacterAnimationSet(String characterId);
}
