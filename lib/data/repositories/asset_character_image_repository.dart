import 'dart:ui' as ui;

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';

/// One atlas decode attempt; never throws, so a parallel batch can clean up
/// every successful image before reporting the first failure.
typedef _DecodeOutcome = ({
  String atlasPath,
  ui.Image? image,
  Object? error,
  StackTrace? stackTrace,
});

/// Loads decoded PNG images for every atlas referenced by a
/// [CharacterAnimationSet].
///
/// Derives each PNG path from its corresponding atlas JSON path by replacing
/// the `.json` extension with `.png`. Validates decoded dimensions against
/// [CharacterAtlasMetadata]. Disposes all previously decoded images if any
/// later load fails.
///
/// All atlases are decoded in parallel: awaiting a character's eleven or so
/// images one at a time only serialises the slowest part of loading, which is
/// why the protagonist's battle art used to take noticeably long to appear.
final class AssetCharacterImageRepository {
  AssetCharacterImageRepository({
    required AssetByteSource byteSource,
    ImageDecoder imageDecoder = const FlutterImageDecoder(),
  }) : _byteSource = byteSource,
       _imageDecoder = imageDecoder;

  final AssetByteSource _byteSource;
  final ImageDecoder _imageDecoder;

  /// Loads a [CharacterImageSet] for the given [animationSet].
  ///
  /// Throws a [ContentFailure] on any read, decode, or dimension failure.
  Future<CharacterImageSet> loadImageSet(
    CharacterAnimationSet animationSet,
  ) async {
    final atlasPaths = animationSet.atlases.keys.toList(growable: false);
    final expectedPaths = atlasPaths.toSet();

    final outcomes = await Future.wait(
      atlasPaths.map((atlasPath) => _decodeAtlas(atlasPath, animationSet)),
    );

    final images = <String, ui.Image>{};
    Object? firstError;
    StackTrace? firstStackTrace;
    for (final outcome in outcomes) {
      final image = outcome.image;
      if (image == null) {
        firstError ??= outcome.error;
        firstStackTrace ??= outcome.stackTrace;
        continue;
      }
      images[outcome.atlasPath] = image;
    }

    if (firstError != null) {
      for (final image in images.values) {
        image.dispose();
      }
      throw firstError is ContentFailure
          ? firstError
          : ContentFailure(
              'Character images could not be loaded: $firstError',
              code: 'image_load_failed',
              stackTrace: firstStackTrace,
            );
    }

    return CharacterImageSet(images: images, expectedPaths: expectedPaths);
  }

  Future<_DecodeOutcome> _decodeAtlas(
    String atlasPath,
    CharacterAnimationSet animationSet,
  ) async {
    String? pngPath;
    ui.Image? image;
    try {
      pngPath = _derivePngPath(atlasPath);
      final metadata = animationSet.atlases[atlasPath]!;
      final bytes = await _byteSource.readBytes(pngPath);
      image = await _imageDecoder.decode(bytes);

      if (image.width != metadata.imageWidth ||
          image.height != metadata.imageHeight) {
        image.dispose();
        return (
          atlasPath: atlasPath,
          image: null,
          error: ContentFailure(
            'Image "$pngPath": decoded dimensions '
            '(${image.width}x${image.height}) do not match atlas metadata '
            '(${metadata.imageWidth}x${metadata.imageHeight}).',
            code: 'image_dimension_mismatch',
          ),
          stackTrace: null,
        );
      }
      return (
        atlasPath: atlasPath,
        image: image,
        error: null,
        stackTrace: null,
      );
    } on ContentFailure catch (failure) {
      image?.dispose();
      return (
        atlasPath: atlasPath,
        image: null,
        error: ContentFailure(
          'Image "${pngPath ?? atlasPath}": ${failure.message}',
          code: failure.code,
          stackTrace: failure.stackTrace,
        ),
        stackTrace: failure.stackTrace,
      );
    } catch (error, stackTrace) {
      image?.dispose();
      return (
        atlasPath: atlasPath,
        image: null,
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Derives the PNG path from an atlas JSON path.
  ///
  /// Replaces the trailing `.json` extension with `.png`. Throws
  /// [ContentFailure] if the path does not end with `.json`.
  String _derivePngPath(String atlasPath) {
    if (!atlasPath.endsWith('.json')) {
      throw ContentFailure(
        'Atlas path "$atlasPath" does not end with .json; '
        'cannot derive PNG path.',
        code: 'invalid_asset_path',
      );
    }
    return '${atlasPath.substring(0, atlasPath.length - 5)}.png';
  }
}
