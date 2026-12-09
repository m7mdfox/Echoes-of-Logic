import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import '../../core/constants/app_assets.dart';
import '../../core/errors/app_failure.dart';

/// A decoded enemy sprite plus the authored frames to draw from it.
///
/// Enemy art is authored as an atlas over one PNG. The Watercooler atlas has a
/// single frame; the Axiom Warden atlas has five horizontal poses. Frames are
/// sorted left to right so pose 0 is always the idle pose the overworld draws.
///
/// Ownership: the instance that decoded the image owns it. [borrow] hands out a
/// non-owning view that can be disposed freely without releasing the shared
/// image, which is what lets the overworld component and the battle stage share
/// one decode.
final class EnemyArt {
  EnemyArt({
    required this.image,
    required Iterable<ui.Rect> frames,
    bool ownsImage = true,
  }) : _frames = List<ui.Rect>.unmodifiable(frames),
       _ownsImage = ownsImage {
    if (this.frames.isEmpty) {
      throw ArgumentError.value(frames, 'frames', 'must not be empty');
    }
  }

  final ui.Image image;

  final List<ui.Rect> _frames;

  final bool _ownsImage;
  bool _disposed = false;

  /// Every authored frame, in left-to-right sheet order.
  List<ui.Rect> get frames => _frames;

  /// The first frame, kept for single-pose callers such as the overworld.
  ui.Rect get sourceRect => _frames.first;

  /// The frame at [index], wrapping around the authored list.
  ui.Rect frameAt(int index) {
    final wrapped = index % _frames.length;
    return _frames[wrapped < 0 ? wrapped + _frames.length : wrapped];
  }

  bool get isDisposed => _disposed;

  /// A non-owning view over the same decoded image.
  EnemyArt borrow() =>
      EnemyArt(image: image, frames: _frames, ownsImage: false);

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

  /// Decodes the Axiom Warden sprite and its five authored pose frames.
  Future<EnemyArt> loadBoss();
}

/// Reads enemy atlases and PNGs from the bundled assets.
final class AssetEnemyArtLoader implements EnemyArtLoader {
  const AssetEnemyArtLoader();

  static const String watercoolerAtlas =
      '${AppAssets.enemiesDirectory}/watercooler.json';
  static const String watercoolerImage =
      '${AppAssets.enemiesDirectory}/watercooler.png';
  static const String bossAtlas = '${AppAssets.enemiesDirectory}/Boss.json';
  static const String bossImage = '${AppAssets.enemiesDirectory}/Boss.png';

  @override
  Future<EnemyArt> loadWatercooler() =>
      _load(atlasPath: watercoolerAtlas, imagePath: watercoolerImage);

  @override
  Future<EnemyArt> loadBoss() =>
      _load(atlasPath: bossAtlas, imagePath: bossImage);

  Future<EnemyArt> _load({
    required String atlasPath,
    required String imagePath,
  }) async {
    final atlasSource = await rootBundle.loadString(atlasPath);
    final frames = _frames(atlasSource, atlasPath);
    final expectedSize = _authoredSize(atlasSource, atlasPath);

    final data = await rootBundle.load(imagePath);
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
          'Image "$imagePath": decoded dimensions '
          '(${image.width}x${image.height}) do not match atlas metadata '
          '(${expectedSize.width.toInt()}x${expectedSize.height.toInt()}).',
          code: 'image_dimension_mismatch',
        );
      }
      return EnemyArt(image: image, frames: frames);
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

  Map<String, Object?> _decodeAtlas(String source, String atlasPath) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        'Atlas "$atlasPath" is not valid JSON: ${error.message}',
        code: 'invalid_atlas_json',
      );
    }
    if (decoded is! Map<String, Object?>) {
      throw ContentFailure(
        'Atlas "$atlasPath" must be a JSON object.',
        code: 'invalid_atlas_json',
      );
    }
    return decoded;
  }

  List<ui.Rect> _frames(String source, String atlasPath) {
    final frames = _decodeAtlas(source, atlasPath)['frames'];
    if (frames is! Map<String, Object?> || frames.isEmpty) {
      throw ContentFailure(
        'Atlas "$atlasPath" must declare at least one frame.',
        code: 'invalid_enemy_atlas',
      );
    }
    final rects = <ui.Rect>[];
    for (final entry in frames.values) {
      final frame = entry is Map<String, Object?> ? entry['frame'] : null;
      if (frame is! Map<String, Object?>) {
        throw ContentFailure(
          'Atlas "$atlasPath" frame is missing its rect.',
          code: 'invalid_enemy_atlas',
        );
      }
      double value(String key) {
        final number = frame[key];
        if (number is! num) {
          throw ContentFailure(
            'Atlas "$atlasPath" frame is missing "$key".',
            code: 'invalid_enemy_atlas',
          );
        }
        return number.toDouble();
      }

      rects.add(
        ui.Rect.fromLTWH(value('x'), value('y'), value('w'), value('h')),
      );
    }
    rects.sort((a, b) => a.left.compareTo(b.left));
    return List<ui.Rect>.unmodifiable(rects);
  }

  ui.Size? _authoredSize(String source, String atlasPath) {
    final meta = _decodeAtlas(source, atlasPath)['meta'];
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

final Map<String, EnemyArt> _sharedEnemyArt = <String, EnemyArt>{};
final Map<String, Future<EnemyArt>> _sharedEnemyArtPending =
    <String, Future<EnemyArt>>{};

/// Loads the sprite for [enemyId] once per process and hands out borrowed views.
///
/// Unknown ids fall back to the Watercooler so a stale placement still draws a
/// shadowed encounter mark instead of an empty tile.
Future<EnemyArt> sharedEnemyArt(
  String enemyId, {
  EnemyArtLoader loader = const AssetEnemyArtLoader(),
}) {
  if (enemyId.trim() == 'pathmere_boss') {
    return sharedBossArt(loader: loader);
  }
  return sharedWatercoolerArt(loader: loader);
}

/// Loads the Watercooler sprite once per process and hands out borrowed views.
Future<EnemyArt> sharedWatercoolerArt({
  EnemyArtLoader loader = const AssetEnemyArtLoader(),
}) {
  return _shared('watercooler', loader.loadWatercooler);
}

/// Loads the Axiom Warden sheet once per process and hands out borrowed views.
Future<EnemyArt> sharedBossArt({
  EnemyArtLoader loader = const AssetEnemyArtLoader(),
}) {
  return _shared('boss', loader.loadBoss);
}

Future<EnemyArt> _shared(String key, Future<EnemyArt> Function() load) {
  final loaded = _sharedEnemyArt[key];
  if (loaded != null && !loaded.isDisposed) {
    return Future<EnemyArt>.value(loaded.borrow());
  }
  final pending = _sharedEnemyArtPending[key];
  if (pending != null) {
    return pending;
  }
  final future = load().then<EnemyArt>(
    (art) {
      _sharedEnemyArt[key] = art;
      return art.borrow();
    },
    onError: (Object error, StackTrace stackTrace) {
      _sharedEnemyArtPending.remove(key);
      throw error;
    },
  );
  _sharedEnemyArtPending[key] = future;
  return future;
}
