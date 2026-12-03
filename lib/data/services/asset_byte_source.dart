import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads raw binary assets, such as PNG atlases.
///
/// The abstraction keeps asset access out of the data layer's decoding logic
/// and lets tests inject a fake source instead of touching the Flutter asset
/// bundle, mirroring [AssetTextSource].
abstract interface class AssetByteSource {
  /// Returns the bytes stored at [assetPath].
  ///
  /// Throws a [ContentFailure] when the asset cannot be read.
  Future<Uint8List> readBytes(String assetPath);
}

/// [AssetByteSource] backed by Flutter's [rootBundle].
final class RootBundleAssetByteSource implements AssetByteSource {
  /// When [bundle] is omitted, the application [rootBundle] is used. It is
  /// injectable so tests can exercise unreadable assets.
  const RootBundleAssetByteSource({AssetBundle? bundle}) : _bundle = bundle;

  final AssetBundle? _bundle;

  @override
  Future<Uint8List> readBytes(String assetPath) async {
    try {
      final byteData = await (_bundle ?? rootBundle).load(assetPath);
      // Respect offset and length: sub-view, not the whole buffer.
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } on FlutterError catch (error, stackTrace) {
      throw ContentFailure(
        'Asset "$assetPath" could not be read: ${error.message}',
        code: 'asset_unavailable',
        stackTrace: stackTrace,
      );
    }
  }
}
