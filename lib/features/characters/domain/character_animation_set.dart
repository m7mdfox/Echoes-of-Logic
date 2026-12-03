import 'character_animation_manifest.dart';
import 'character_atlas_metadata.dart';
import 'character_body_animation.dart';
import 'character_portrait.dart';
import 'character_reaction.dart';

/// A character's complete, validated animation metadata.
///
/// This is the finished result of the asset pipeline: the decoded manifest and
/// the decoded atlas metadata for every atlas the manifest references. It
/// contains no image bytes and no rendering types; image decoding and engine
/// adapters stay outside the domain layer.
///
/// Construction enforces the closed-world invariant: the atlas keys must be
/// exactly the paths referenced by the manifest, with no missing entries and no
/// unrelated ones. Collections are copied and exposed read-only.
final class CharacterAnimationSet {
  CharacterAnimationSet({
    required this.manifest,
    required Map<String, CharacterAtlasMetadata> atlases,
  }) : _atlases = Map<String, CharacterAtlasMetadata>.unmodifiable(atlases),
       _bodyAnimations = List<CharacterBodyAnimation>.unmodifiable(
         manifest.bodyAnimations,
       ),
       _reactions = List<CharacterReaction>.unmodifiable(manifest.reactions),
       _portraits = List<CharacterPortrait>.unmodifiable(manifest.portraits) {
    _validateAtlasCoverage();
  }

  final CharacterAnimationManifest manifest;

  final Map<String, CharacterAtlasMetadata> _atlases;
  final List<CharacterBodyAnimation> _bodyAnimations;
  final List<CharacterReaction> _reactions;
  final List<CharacterPortrait> _portraits;

  String get characterId => manifest.id;

  /// Atlas metadata keyed by the asset path the manifest declares.
  Map<String, CharacterAtlasMetadata> get atlases => _atlases;

  List<CharacterBodyAnimation> get bodyAnimations => _bodyAnimations;
  List<CharacterReaction> get reactions => _reactions;
  List<CharacterPortrait> get portraits => _portraits;

  /// Metadata for [atlasPath], which must be referenced by the manifest.
  CharacterAtlasMetadata atlasFor(String atlasPath) {
    final atlas = _atlases[atlasPath];
    if (atlas == null) {
      throw StateError('No atlas metadata loaded for "$atlasPath".');
    }
    return atlas;
  }

  void _validateAtlasCoverage() {
    final referenced = _referencedAtlasPaths();
    for (final path in referenced) {
      if (!_atlases.containsKey(path)) {
        throw ArgumentError.value(
          path,
          'atlases',
          'must contain every atlas the manifest references',
        );
      }
    }
    for (final path in _atlases.keys) {
      if (!referenced.contains(path)) {
        throw ArgumentError.value(
          path,
          'atlases',
          'must not contain atlases the manifest does not reference',
        );
      }
    }
  }

  Set<String> _referencedAtlasPaths() {
    final paths = <String>{};
    for (final animation in _bodyAnimations) {
      paths.add(animation.atlasPath);
    }
    for (final reaction in _reactions) {
      paths.add(reaction.atlasPath);
    }
    for (final portrait in _portraits) {
      paths.add(portrait.atlasPath);
    }
    return paths;
  }

  @override
  String toString() =>
      'CharacterAnimationSet($characterId, ${_atlases.length} atlases)';
}
