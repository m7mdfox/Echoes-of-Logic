import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Reads bundled text assets, such as authored JSON content.
///
/// The abstraction keeps asset access out of the data layer's codec and lets
/// tests inject a fake source instead of touching the Flutter asset bundle.
abstract interface class AssetTextSource {
  /// Returns the text stored at [assetPath].
  ///
  /// Throws a `ContentFailure` when the asset cannot be read or decoded.
  Future<String> readText(String assetPath);
}

/// [AssetTextSource] backed by Flutter's [rootBundle].
final class RootBundleAssetTextSource implements AssetTextSource {
  /// When [bundle] is omitted, the application [rootBundle] is used. It is
  /// injectable so tests can exercise unreadable and undecodable asset bytes.
  const RootBundleAssetTextSource({AssetBundle? bundle}) : _bundle = bundle;

  final AssetBundle? _bundle;

  @override
  Future<String> readText(String assetPath) async {
    try {
      return await (_bundle ?? rootBundle).loadString(assetPath);
    } on FlutterError catch (error, stackTrace) {
      throw ContentFailure(
        'Asset "$assetPath" could not be read: ${error.message}',
        code: 'asset_unavailable',
        stackTrace: stackTrace,
      );
    } on FormatException catch (error, stackTrace) {
      throw ContentFailure(
        'Asset "$assetPath" is not valid UTF-8 text: ${error.message}',
        code: 'asset_malformed',
        stackTrace: stackTrace,
      );
    }
  }
}
