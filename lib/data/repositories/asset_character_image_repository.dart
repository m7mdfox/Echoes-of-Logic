import 'dart:ui' as ui;

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';

/// Loads decoded PNG images for every atlas referenced by a
/// [CharacterAnimationSet].
///
/// Derives each PNG path from its corresponding atlas JSON path by replacing
/// the `.json` extension with `.png`. Validates decoded dimensions against
/// [CharacterAtlasMetadata]. Disposes all previously decoded images if any
/// later load fails.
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
    final images = <String, ui.Image>{};

    try {
      for (final atlasPath in atlasPaths) {
        final pngPath = _derivePngPath(atlasPath);
        final metadata = animationSet.atlases[atlasPath]!;

        final bytes = await _byteSource.readBytes(pngPath);
        final ui.Image image;
        try {
          image = await _imageDecoder.decode(bytes);
        } on ContentFailure catch (failure) {
          throw ContentFailure(
            'Image "$pngPath": ${failure.message}',
            code: failure.code,
            stackTrace: failure.stackTrace,
          );
        }

        if (image.width != metadata.imageWidth ||
            image.height != metadata.imageHeight) {
          image.dispose();
          throw ContentFailure(
            'Image "$pngPath": decoded dimensions '
            '(${image.width}x${image.height}) do not match atlas metadata '
            '(${metadata.imageWidth}x${metadata.imageHeight}).',
            code: 'image_dimension_mismatch',
          );
        }

        images[atlasPath] = image;
      }
    } catch (error) {
      // Dispose all successfully decoded images on any failure.
      for (final image in images.values) {
        image.dispose();
      }
      rethrow;
    }

    return CharacterImageSet(images: images, expectedPaths: expectedPaths);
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
