import 'dart:ui' as ui;

/// Game-facing contract for loading a world map image from an asset path.
///
/// The interface lives in the game layer so [EchoesGame] and its tests can
/// depend on it without importing Flutter asset I/O or the data layer. The
/// concrete implementation lives in `lib/app/loaders/`.
abstract interface class MapImageLoader {
  /// Loads and decodes the image stored at [assetPath].
  ///
  /// Throws a [ContentFailure] (or equivalent) when the asset cannot be read
  /// or decoded. Ownership of the returned [ui.Image] transfers to the caller.
  Future<ui.Image> loadMapImage(String assetPath);
}
