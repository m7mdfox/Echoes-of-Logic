import 'dart:ui' as ui;

import '../../data/services/asset_byte_source.dart';
import '../../data/services/image_decoder.dart';
import '../../game/world/map_image_loader.dart';

/// Composition-layer implementation of [MapImageLoader].
///
/// Wires [RootBundleAssetByteSource] to [FlutterImageDecoder], mirroring the
/// character image pipeline. Lives in `lib/app` because it composes `lib/data`
/// adapters with `lib/game` types.
final class AssetMapImageLoader implements MapImageLoader {
  AssetMapImageLoader({AssetByteSource? byteSource, ImageDecoder? imageDecoder})
    : _byteSource = byteSource ?? const RootBundleAssetByteSource(),
      _imageDecoder = imageDecoder ?? const FlutterImageDecoder();

  final AssetByteSource _byteSource;
  final ImageDecoder _imageDecoder;

  @override
  Future<ui.Image> loadMapImage(String assetPath) async {
    final bytes = await _byteSource.readBytes(assetPath);
    return _imageDecoder.decode(bytes);
  }
}
