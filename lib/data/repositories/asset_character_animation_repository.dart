import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/aseprite_atlas_json_codec.dart';
import 'package:echoes_of_logic/data/serialization/character_animation_manifest_json_codec.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_repository.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_validator.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Loads a character's complete animation metadata from bundled assets.
///
/// Uses [AssetTextSource] for asset reading, the Phase 3A.1 manifest and atlas
/// codecs for decoding, and [CharacterAnimationValidator] for cross-file frame
/// checks. No PNG decoding, Flame adapters, or provider wiring is included.
final class AssetCharacterAnimationRepository
    implements CharacterAnimationRepository {
  AssetCharacterAnimationRepository({
    required AssetTextSource textSource,
    CharacterAnimationManifestJsonCodec manifestCodec =
        const CharacterAnimationManifestJsonCodec(),
    AsepriteAtlasJsonCodec atlasCodec = const AsepriteAtlasJsonCodec(),
    CharacterAnimationValidator validator = const CharacterAnimationValidator(),
    String assetRoot = 'assets/',
    String manifestDirectory = 'assets/game_data/characters/',
  }) : _textSource = textSource,
       _manifestCodec = manifestCodec,
       _atlasCodec = atlasCodec,
       _validator = validator,
       _assetRoot = assetRoot,
       _manifestDirectory = manifestDirectory;

  static final RegExp _safeCharacterId = RegExp(r'^[A-Za-z0-9_-]+$');

  final AssetTextSource _textSource;
  final CharacterAnimationManifestJsonCodec _manifestCodec;
  final AsepriteAtlasJsonCodec _atlasCodec;
  final CharacterAnimationValidator _validator;
  final String _assetRoot;
  final String _manifestDirectory;

  @override
  Future<CharacterAnimationSet> loadCharacterAnimationSet(
    String characterId,
  ) async {
    if (!_safeCharacterId.hasMatch(characterId)) {
      throw ContentFailure(
        'Character id "$characterId" must be a single safe path segment',
        code: 'invalid_character_id',
      );
    }

    final manifestPath = '$_manifestDirectory$characterId.json';

    final manifestSource = await _textSource.readText(manifestPath);
    final manifest = _manifestCodec.decode(manifestSource);

    if (manifest.id != characterId) {
      throw ContentFailure(
        '$manifestPath: manifest id "${manifest.id}" does not match '
        'requested character "$characterId"',
        code: 'character_id_mismatch',
      );
    }

    // Validate all atlas paths before reading any atlas.
    final referencedPaths = _referencedAtlasPaths(manifest);
    for (final atlasPath in referencedPaths) {
      _validateAtlasPath(manifestPath, atlasPath);
    }

    // Read and decode each unique atlas once, in first-reference order.
    final atlases = <String, CharacterAtlasMetadata>{};
    for (final atlasPath in referencedPaths) {
      final atlasSource = await _textSource.readText(atlasPath);
      CharacterAtlasMetadata atlas;
      try {
        atlas = _atlasCodec.decode(atlasSource);
      } on ContentFailure catch (error) {
        throw ContentFailure(
          'Atlas "$atlasPath": ${error.message}',
          code: error.code,
          stackTrace: error.stackTrace,
        );
      }
      atlases[atlasPath] = atlas;
    }

    // Cross-validate frame references.
    try {
      _validator.validate(manifest: manifest, atlases: atlases);
    } on ArgumentError catch (error) {
      throw ContentFailure(
        '$manifestPath: ${error.message}',
        code: 'invalid_frame_reference',
      );
    }

    return CharacterAnimationSet(manifest: manifest, atlases: atlases);
  }

  List<String> _referencedAtlasPaths(CharacterAnimationManifest manifest) {
    final paths = <String>[];
    final seen = <String>{};
    void add(String path) {
      if (seen.add(path)) {
        paths.add(path);
      }
    }

    for (final animation in manifest.bodyAnimations) {
      add(animation.atlasPath);
    }
    for (final reaction in manifest.reactions) {
      add(reaction.atlasPath);
    }
    for (final portrait in manifest.portraits) {
      add(portrait.atlasPath);
    }
    return paths;
  }

  void _validateAtlasPath(String manifestPath, String atlasPath) {
    final segments = atlasPath.split('/');
    final hasInvalidSegment = segments.any(
      (segment) => segment.isEmpty || segment == '.' || segment == '..',
    );
    if (!atlasPath.startsWith(_assetRoot) ||
        atlasPath.contains(RegExp(r'\\')) ||
        hasInvalidSegment) {
      throw ContentFailure(
        '$manifestPath: atlas path "$atlasPath" must be an asset-root-relative '
        '"assets/" path without traversal',
        code: 'invalid_asset_path',
      );
    }
  }
}
