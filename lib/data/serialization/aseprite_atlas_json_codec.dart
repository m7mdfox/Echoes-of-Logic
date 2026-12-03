import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_frame.dart';
import 'package:echoes_of_logic/features/characters/domain/character_atlas_metadata.dart';

/// Decodes LibreSprite/Aseprite hash-format atlas JSON into metadata.
///
/// The codec reads frame rectangles, sizes and durations only. It never opens,
/// decodes or measures the PNG named by `meta.image`, and it never uses that
/// path: atlases authored on another machine may carry absolute paths, which are
/// deliberately ignored.
///
/// `meta.frameTags` is accepted as non-authoritative metadata and ignored; the
/// manifest declares playback order explicitly. Rotated and trimmed atlases are
/// rejected because the contract describes plain frame rectangles only.
final class AsepriteAtlasJsonCodec {
  const AsepriteAtlasJsonCodec();

  static const List<String> _rootFields = <String>['frames', 'meta'];
  static const List<String> _frameFields = <String>[
    'frame',
    'rotated',
    'trimmed',
    'spriteSourceSize',
    'sourceSize',
    'duration',
  ];
  static const List<String> _rectFields = <String>['x', 'y', 'w', 'h'];
  static const List<String> _sizeFields = <String>['w', 'h'];
  static const List<String> _metaFields = <String>[
    'app',
    'version',
    'image',
    'format',
    'size',
    'scale',
    'frameTags',
    'layers',
  ];

  /// Decodes [source] into validated [CharacterAtlasMetadata].
  CharacterAtlasMetadata decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        '$jsonDocumentRoot: malformed JSON: ${error.message}',
        code: 'malformed_json',
      );
    }

    final root = readJsonObject(decoded, jsonDocumentRoot);
    rejectUnknownJsonFields(root, _rootFields, jsonDocumentRoot);

    final meta = readJsonObjectField(root, 'meta', jsonDocumentRoot);
    final imageSize = _decodeImageSize(meta);

    final frameValues = readJsonObjectField(root, 'frames', jsonDocumentRoot);
    final frames = <String, CharacterAtlasFrame>{};
    for (final entry in frameValues.entries) {
      frames[entry.key] = _decodeFrame(
        entry.value,
        jsonChildPath(r'$.frames', entry.key),
        imageSize,
      );
    }

    try {
      return CharacterAtlasMetadata(
        imageWidth: imageSize.width,
        imageHeight: imageSize.height,
        frames: frames,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(r'$.frames', error);
    }
  }

  _AtlasSize _decodeImageSize(Map<String, Object?> meta) {
    const metaPath = r'$.meta';
    rejectUnknownJsonFields(meta, _metaFields, metaPath);
    for (final key in <String>['app', 'version', 'image', 'format', 'scale']) {
      if (meta.containsKey(key)) {
        readJsonString(meta, key, metaPath);
      }
    }
    if (meta.containsKey('frameTags')) {
      readJsonList(meta, 'frameTags', metaPath);
    }
    if (meta.containsKey('layers')) {
      readJsonList(meta, 'layers', metaPath);
    }

    final sizePath = jsonChildPath(metaPath, 'size');
    final size = readJsonObjectField(meta, 'size', metaPath);
    rejectUnknownJsonFields(size, _sizeFields, sizePath);
    final width = readJsonInteger(size, 'w', sizePath);
    final height = readJsonInteger(size, 'h', sizePath);
    if (width <= 0 || height <= 0) {
      throw ContentFailure(
        '$sizePath: image width and height must be positive',
        code: 'invalid_value',
      );
    }
    return _AtlasSize(width, height);
  }

  CharacterAtlasFrame _decodeFrame(
    Object? value,
    String path,
    _AtlasSize imageSize,
  ) {
    final map = readJsonObject(value, path);
    rejectUnknownJsonFields(map, _frameFields, path);

    if (readJsonBoolean(map, 'rotated', path)) {
      throw ContentFailure(
        '${jsonChildPath(path, 'rotated')}: rotated frames are not supported',
        code: 'unsupported_atlas_feature',
      );
    }
    if (readJsonBoolean(map, 'trimmed', path)) {
      throw ContentFailure(
        '${jsonChildPath(path, 'trimmed')}: trimmed frames are not supported',
        code: 'unsupported_atlas_feature',
      );
    }

    final framePath = jsonChildPath(path, 'frame');
    final rect = readJsonObjectField(map, 'frame', path);
    rejectUnknownJsonFields(rect, _rectFields, framePath);
    final left = readJsonInteger(rect, 'x', framePath);
    final top = readJsonInteger(rect, 'y', framePath);
    final width = readJsonInteger(rect, 'w', framePath);
    final height = readJsonInteger(rect, 'h', framePath);

    final durationPath = jsonChildPath(path, 'duration');
    final durationMs = readJsonInteger(map, 'duration', path);
    if (durationMs <= 0) {
      throw ContentFailure(
        '$durationPath: must be strictly positive',
        code: 'invalid_value',
      );
    }

    final CharacterAtlasFrame frame;
    try {
      frame = CharacterAtlasFrame(
        left: left,
        top: top,
        width: width,
        height: height,
        durationMs: durationMs,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(framePath, error);
    }

    final sourceSizePath = jsonChildPath(path, 'sourceSize');
    final sourceSize = readJsonObjectField(map, 'sourceSize', path);
    rejectUnknownJsonFields(sourceSize, _sizeFields, sourceSizePath);
    if (readJsonInteger(sourceSize, 'w', sourceSizePath) != width ||
        readJsonInteger(sourceSize, 'h', sourceSizePath) != height) {
      throw ContentFailure(
        '$sourceSizePath: untrimmed frames must match the source size',
        code: 'invalid_value',
      );
    }

    final spriteSizePath = jsonChildPath(path, 'spriteSourceSize');
    final spriteSize = readJsonObjectField(map, 'spriteSourceSize', path);
    rejectUnknownJsonFields(spriteSize, _rectFields, spriteSizePath);
    if (readJsonInteger(spriteSize, 'x', spriteSizePath) != 0 ||
        readJsonInteger(spriteSize, 'y', spriteSizePath) != 0 ||
        readJsonInteger(spriteSize, 'w', spriteSizePath) != width ||
        readJsonInteger(spriteSize, 'h', spriteSizePath) != height) {
      throw ContentFailure(
        '$spriteSizePath: untrimmed, unrotated frames must cover the whole '
        'source rectangle',
        code: 'invalid_value',
      );
    }

    if (frame.right > imageSize.width || frame.bottom > imageSize.height) {
      throw ContentFailure(
        '$framePath: frame must fit inside the '
        '${imageSize.width} x ${imageSize.height} atlas',
        code: 'invalid_value',
      );
    }
    return frame;
  }
}

final class _AtlasSize {
  const _AtlasSize(this.width, this.height);

  final int width;
  final int height;
}
