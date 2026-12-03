import 'character_animation_manifest.dart';
import 'character_atlas_metadata.dart';

/// Cross-validates manifest frame references against decoded atlas metadata.
///
/// This is pure metadata validation: it never opens, decodes or measures a PNG.
/// A missing atlas or an unknown frame key means the manifest and the atlas set
/// disagree, which is a content defect rather than a recoverable state.
final class CharacterAnimationValidator {
  const CharacterAnimationValidator();

  /// Throws [ArgumentError] naming the offending animation when a referenced
  /// atlas is absent or a referenced frame key is unknown.
  void validate({
    required CharacterAnimationManifest manifest,
    required Map<String, CharacterAtlasMetadata> atlases,
  }) {
    for (final animation in manifest.bodyAnimations) {
      _validateFrames(
        animation.id,
        animation.atlasPath,
        animation.frameKeys,
        atlases,
      );
    }
    for (final reaction in manifest.reactions) {
      _validateFrames(
        reaction.id,
        reaction.atlasPath,
        reaction.frameKeys,
        atlases,
      );
    }
    for (final portrait in manifest.portraits) {
      _validateFrames(portrait.id, portrait.atlasPath, <String>[
        portrait.frameKey,
      ], atlases);
    }
  }

  void _validateFrames(
    String animationId,
    String atlasPath,
    List<String> frameKeys,
    Map<String, CharacterAtlasMetadata> atlases,
  ) {
    final atlas = atlases[atlasPath];
    if (atlas == null) {
      throw ArgumentError.value(
        atlasPath,
        'atlasPath',
        'animation $animationId references an atlas that was not provided',
      );
    }
    for (final key in frameKeys) {
      if (!atlas.containsFrame(key)) {
        throw ArgumentError.value(
          key,
          'frameKeys',
          'animation $animationId references a frame missing from $atlasPath',
        );
      }
    }
  }
}
