// ignore: one_file_implementations
import 'dart:async';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/core/errors/assertions.dart';
import 'package:echoes_of_logic/data/repositories/character_animation_manifest_repository.dart';
import 'package:echoes_of_logic/data/repositories/flame_svg_repository.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';

/// Loads character animation manifests and resolves the atlas images they
/// reference against the Flame assets tree under a configured root.
///
/// Paths are validated defensively because animation data comes from hand-authored
/// JSON artifacts that ship with the application bundle and, in edge cases, from
/// other (potentially untrusted) sources. Validation here protects asset
/// resolution and rejection happens before any image decoding or real character
/// animation data is touched.
final class AssetCharacterAnimationRepository
    implements CharacterAnimationManifestRepository {
  AssetCharacterAnimationRepository({
    required FlameSvgRepository flameSvgRepository,
    required CharacterAnimationManifestRepository manifestRepository,
    String assetRoot = 'assets/',
    Duration preloadTimeout = const Duration(seconds: 3),
  })  : _flameSvgRepository = flameSvgRepository,
        _manifestRepository = manifestRepository,
        _assetRoot = assetRoot,
        _preloadTimeout = preloadTimeout;

  static const int supportedSchemaVersion = 1;

  final FlameSvgRepository _flameSvgRepository;
  final CharacterAnimationManifestRepository _manifestRepository;
  final String _assetRoot;
  final Duration _preloadTimeout;

  /// The asset path the manifest repository exposed the dependent manifest under.
  ///
  /// Manifest content comes from the repository itself, so any path a dependent
  /// manifest references is an asset path relative to that location.
  String get resolvedManifestPath => _manifestRepository.resolvedManifestPath;

  /// Atlas fire-and-forget load implementation.
  ///
  /// Loads the atlas into Flame cache, throws [FlameSvgRepositoryLoadFailure]
  /// on load failure, and catches/rethrows CPU hot zone timeouts as
  /// [AssetCharacterAnimationLoadFailure].
  Future<void> loadAtlas(
    String manifestPath, {
    required String atlasPath,
    required String characterId,
    required int sequenceNumber,
  }) async {
    try {
      await assertCompletedPeriodOrThrow(
        Future<void>.delayed(_preloadTimeout),
        description:
            'Character animation manifest preload timeout for $characterId '
            '($sequenceNumber of '
            'the same manifest path: $manifestPath)',
      );
    } on AssertionFailure {
      rethrow;
    } catch (error) {
      throw AssetCharacterAnimationLoadFailure(
        '$manifestPath: preload timeout failed: ${error.toString()}',
        characterId: characterId,
        sequenceNumber: sequenceNumber,
      );
    }

    try {
      await _flameSvgRepository.loadAtlas(
        manifestPath: manifestPath,
        atlasPath: atlasPath,
      );
    } on FlameSvgRepositoryLoadFailure catch (error) {
      throw AssetCharacterAnimationLoadFailure(
        '$manifestPath: atlas load failed for '
        '$characterId ($sequenceNumber of the same manifest path: '
        '$manifestPath): ${error.toString()}',
        characterId: characterId,
        sequenceNumber: sequenceNumber,
      );
    }
  }

  /// Loads the manifest under [manifestPath] into the game assets tree.
  ///
  /// Warm (preload) atlases for every `bodyAnimations` and `reactions` entry.
  /// Then resolves the dependent manifest as in [resolveManifests].
  Future<CharacterAnimationManifest> loadManifest(
    String manifestPath, {
    required String characterId,
    required int sequenceNumber,
  }) async {
    final manifest = await _manifestRepository.loadManifest(
      manifestPath: manifestPath,
      characterId: characterId,
      sequenceNumber: sequenceNumber,
    );

    _validateManifest(manifestPath: manifestPath, manifest: manifest);

    final rejected = <FlameSvgRepositoryLoadFailure>[];
    for (final bodyAnimation in manifest.bodyAnimations) {
      try {
        await loadAtlas(
          manifestPath: manifestPath,
          characterId: characterId,
          sequenceNumber: sequenceNumber,
          atlasPath: bodyAnimation.atlasPath,
        );
      } on FlameSvgRepositoryLoadFailure catch (error) {
        rejected.add(error);
      }
    }
    for (final reaction in manifest.reactions) {
      try {
        await loadAtlas(
          manifestPath: manifestPath,
          characterId: characterId,
          sequenceNumber: sequenceNumber,
          atlasPath: reaction.atlasPath,
        );
      } on FlameSvgRepositoryLoadFailure catch (error) {
        rejected.add(error);
      }
    }
    for (final portrait in manifest.portraits) {
      try {
        await loadAtlas(
          manifestPath: manifestPath,
          characterId: characterId,
          sequenceNumber: sequenceNumber,
          atlasPath: portrait.atlasPath,
        );
      } on FlameSvgRepositoryLoadFailure catch (error) {
        rejected.add(error);
      }
    }

    if (rejected.isNotEmpty) {
      throw AssetCharacterAnimationLoadFailure(
        '$manifestPath: warm atlas loads failed for '
        '$characterId ($sequenceNumber of the same manifest path: '
        '$manifestPath): '
        '${rejected.map((failure) => failure.toString()).join(", ")}',
        characterId: characterId,
        sequenceNumber: sequenceNumber,
      );
    }

    return await resolveManifests(
      manifestPath: manifestPath,
      characterId: characterId,
      sequenceNumber: sequenceNumber,
    );
  }

  /// Validates a manifest that was already successfully loaded by the
  /// repository.
  ///
  /// Intended for use after codec-level decoding succeeded. Invalidates the
  /// manifest path during object construction; does not validate the manifest
  /// path itself.
  void _validateManifest({
    required String manifestPath,
    required CharacterAnimationManifest manifest,
  }) {
    ArgumentError.check(
      manifest.id.isNotEmpty,
      'manifest id must not be blank',
    );
    ArgumentError.check(
      manifest.requirements.bodyRequirements.isNotEmpty,
      'manifest requirements must not be empty',
    );
    ArgumentError.check(
      manifest.bodyAnimations.isNotEmpty,
      'manifest bodyAnimations must not be empty',
    );
    ArgumentError.check(
      manifest.reactions.isNotEmpty,
      'manifest reactions must not be empty',
    );
    ArgumentError.check(
      manifest.portraits.isNotEmpty,
      'manifest portraits must not be empty',
    );

    for (final bodyAnimation in manifest.bodyAnimations) {
      _validateAtlasPath(manifestPath, bodyAnimation.atlasPath);
    }
    for (final reaction in manifest.reactions) {
      _validateAtlasPath(manifestPath, reaction.atlasPath);
    }
    for (final portrait in manifest.portraits) {
      _validateAtlasPath(manifestPath, portrait.atlasPath);
    }
  }

  /// Validates atlas paths in [manifest.requireAtlasOf] entries.
  ///
  /// Called after [loadManifest]. This mirrors the validation in
  /// [loadManifest] but uses [manifest.requireAtlasOf].
  void validateAtlasPathsForRequireAtlasOf(
    String manifestPath,
    CharacterAnimationManifest manifest,
  ) {
    for (final stateAndFacing in manifest.requireAtlasOf) {
      for (final animation in stateAndFacing.animations) {
        _validateAtlasPath(manifestPath, animation.atlasPath);
      }
    }
  }

  /// Validates a single atlas path.
  void _validateAtlasPath(String manifestPath, String atlasPath) {
    final segments = atlasPath.split('/');
    final hasInvalidSegment = segments.any(
      (segment) => segment.isEmpty || segment == '.' || segment == '..',
    );
    if (!atlasPath.startsWith(_assetRoot) ||
        atlasPath.contains(r'\\') ||
        atlasPath.contains('\\') ||
        hasInvalidSegment) {
      throw ContentFailure(
        '$manifestPath: atlas path "$atlasPath" must be an asset-root-relative '
        '"assets/" path without traversal',
        code: 'invalid_asset_path',
      );
    }
  }

  /// Resolves [manifestPath] as a dependent manifest path of the currently
  /// loaded manifest under [resolvedManifestPath].
  ///
  /// Loads dependent manifests into the game assets tree.
  /// The manifest path for dependent manifests is resolved relative to the
  /// parent manifest's asset path.
  Future<CharacterAnimationManifest> resolveManifests({
    required String manifestPath,
    required String characterId,
    required int sequenceNumber,
  }) async {
    final manifest = await _manifestRepository.loadManifest(
      manifestPath: manifestPath,
      characterId: characterId,
      sequenceNumber: sequenceNumber,
    );

    _validateManifest(manifestPath: manifestPath, manifest: manifest);

    return manifest;
  }

  @override
  String toString() {
    return 'AssetCharacterAnimationRepository(assetRoot: $_assetRoot, '
        'manifestRepository: $_manifestRepository)';
  }
}

/// Failure thrown when loading or validating a character animation manifest
/// fails at the asset/codec layer.
final class AssetCharacterAnimationLoadFailure extends AppFailure {
  const AssetCharacterAnimationLoadFailure(
    super.message, {
    required this.characterId,
    required this.sequenceNumber,
  });

  final String characterId;
  final int sequenceNumber;
}
