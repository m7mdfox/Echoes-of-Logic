import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../../core/constants/app_assets.dart';
import '../../core/errors/app_failure.dart';

/// A decoded enemy sprite plus the authored region to draw from it.
///
/// Enemy art is authored as a single-frame atlas (`watercooler.json`) over one
/// PNG, so the sprite is the whole image; the atlas is still read so the frame
/// rectangle and authored size come from content rather than a hard-coded
/// guess.
///
/// Ownership: the instance that decoded the image owns it. [borrow] hands out a
/// non-owning view that can be disposed freely without releasing the shared
/// image, which is what lets the overworld component and the battle stage share
/// one decode.
final class EnemyArt {
  EnemyArt({
    required this.image,
    required this.sourceRect,
    bool ownsImage = true,
  }) : _ownsImage = ownsImage;

  final ui.Image image;

  /// The authored frame inside [image], in image pixels.
  final ui.Rect sourceRect;

  final bool _ownsImage;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// A non-owning view over the same decoded image.
  EnemyArt borrow() =>
      EnemyArt(image: image, sourceRect: sourceRect, ownsImage: false);

  /// Releases the image when this instance owns it. Idempotent.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    if (_ownsImage) {
      image.dispose();
    }
  }
}

/// Loads an encounter's enemy art.
abstract interface class EnemyArtLoader {
  /// Decodes the Watercooler sprite and its authored frame.
  Future<EnemyArt> loadWatercooler();
}

/// Reads the Watercooler atlas and PNG from the bundled assets.
final class AssetEnemyArtLoader implements EnemyArtLoader {
  const AssetEnemyArtLoader();

  static const String watercoolerAtlas =
      '${AppAssets.enemiesDirectory}/watercooler.json';
  static const String watercoolerImage =
      '${AppAssets.enemiesDirectory}/watercooler.png';

  @override
  Future<EnemyArt> loadWatercooler() async {
    final atlasSource = await rootBundle.loadString(watercoolerAtlas);
    final frame = _singleFrame(atlasSource);
    final expectedSize = _authoredSize(atlasSource);

    final data = await rootBundle.load(watercoolerImage);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final info = await codec.getNextFrame();
      final image = info.image;
      if (expectedSize != null &&
          (image.width != expectedSize.width ||
              image.height != expectedSize.height)) {
        image.dispose();
        throw ContentFailure(
          'Image "$watercoolerImage": decoded dimensions '
          '(${image.width}x${image.height}) do not match atlas metadata '
          '(${expectedSize.width.toInt()}x${expectedSize.height.toInt()}).',
          code: 'image_dimension_mismatch',
        );
      }
      return EnemyArt(image: image, sourceRect: frame);
    } on ContentFailure {
      rethrow;
    } catch (error, stackTrace) {
      throw ContentFailure(
        'Enemy image could not be decoded: $error',
        code: 'image_decode_failed',
        stackTrace: stackTrace,
      );
    } finally {
      codec.dispose();
    }
  }

  Map<String, Object?> _decodeAtlas(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        'Atlas "$watercoolerAtlas" is not valid JSON: ${error.message}',
        code: 'invalid_atlas_json',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw ContentFailure(
        'Atlas "$watercoolerAtlas" must be a JSON object.',
        code: 'invalid_atlas_json',
      );
    }
    return decoded;
  }

  ui.Rect _singleFrame(String source) {
    final frames = _decodeAtlas(source)['frames'];
    if (frames is! Map<String, Object?> || frames.length != 1) {
      throw ContentFailure(
        'Atlas "$watercoolerAtlas" must declare exactly one frame.',
        code: 'invalid_enemy_atlas',
      );
    }
    final entry = frames.values.single;
    final frame = entry is Map<String, Object?> ? entry['frame'] : null;
    if (frame is! Map<String, Object?>) {
      throw ContentFailure(
        'Atlas "$watercoolerAtlas" frame is missing its rect.',
        code: 'invalid_enemy_atlas',
      );
    }
    double value(String key) {
      final number = frame[key];
      if (number is! num) {
        throw ContentFailure(
          'Atlas "$watercoolerAtlas" frame is missing "$key".',
          code: 'invalid_enemy_atlas',
        );
      }
      return number.toDouble();
    }

    return ui.Rect.fromLTWH(value('x'), value('y'), value('w'), value('h'));
  }

  ui.Size? _authoredSize(String source) {
    final meta = _decodeAtlas(source)['meta'];
    final size = meta is Map<String, Object?> ? meta['size'] : null;
    if (size is! Map<String, Object?>) {
      return null;
    }
    final width = size['w'];
    final height = size['h'];
    if (width is! num || height is! num) {
      return null;
    }
    return ui.Size(width.toDouble(), height.toDouble());
  }
}

EnemyArt? _sharedWatercooler;
Future<EnemyArt>? _sharedWatercoolerPending;

/// Loads the Watercooler sprite once per process and hands out borrowed views.
///
/// The overworld placement and the battle stage both need this one 27x43
/// sprite. Decoding it twice would be wasted work, so the first caller decodes
/// it and every later caller - including later battles - reuses it. The owning
/// instance lives for the process; the images are part of the bundled content
/// and stay valid for the app's lifetime.
Future<EnemyArt> sharedWatercoolerArt({
  EnemyArtLoader loader = const AssetEnemyArtLoader(),
}) {
  final loaded = _sharedWatercooler;
  if (loaded != null && !loaded.isDisposed) {
    return Future<EnemyArt>.value(loaded.borrow());
  }
  final pending = _sharedWatercoolerPending;
  if (pending != null) {
    return pending;
  }
  final future = loader.loadWatercooler().then<EnemyArt>(
    (art) {
      _sharedWatercooler = art;
      return art.borrow();
    },
    onError: (Object error, StackTrace stackTrace) {
      _sharedWatercoolerPending = null;
      throw error;
    },
  );
  _sharedWatercoolerPending = future;
  return future;
}
