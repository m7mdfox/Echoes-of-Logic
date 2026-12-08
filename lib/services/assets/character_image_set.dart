import 'dart:ui' as ui;

/// A character's decoded atlas images, keyed by atlas JSON path.
///
/// Owns every [ui.Image] it contains. Callers must call [dispose] when the
/// images are no longer needed; after disposal, [imageFor] throws [StateError].
final class CharacterImageSet {
  CharacterImageSet({
    required Map<String, ui.Image> images,
    required Set<String> expectedPaths,
    bool ownsImages = true,
  }) : _images = Map<String, ui.Image>.unmodifiable(images),
       _ownsImages = ownsImages {
    if (!_images.keys.toSet().containsAll(expectedPaths) ||
        !expectedPaths.containsAll(_images.keys.toSet())) {
      throw ArgumentError(
        'CharacterImageSet keys must exactly match expected atlas paths. '
        'Expected: $expectedPaths, got: ${_images.keys.toSet()}.',
      );
    }
  }

  final Map<String, ui.Image> _images;
  final bool _ownsImages;
  bool _disposed = false;

  /// A view over the same decoded images that never disposes them.
  ///
  /// Used to hand one decoded set to more than one owner (the overworld engine
  /// and the battle stage) without risking a double free: the creating set
  /// stays the sole owner and every borrowed view disposes only itself.
  CharacterImageSet borrow() {
    if (_disposed) {
      throw StateError('CharacterImageSet has been disposed.');
    }
    return CharacterImageSet(
      images: _images,
      expectedPaths: _images.keys.toSet(),
      ownsImages: false,
    );
  }

  /// The number of decoded images in this set.
  int get length => _images.length;

  /// An unmodifiable view of the decoded images keyed by atlas JSON path.
  Map<String, ui.Image> get images => _images;

  /// Returns the decoded image for [atlasPath].
  ///
  /// Throws [StateError] if this set has been disposed.
  /// Throws [ArgumentError] if [atlasPath] is not a key in this set.
  ui.Image imageFor(String atlasPath) {
    if (_disposed) {
      throw StateError('CharacterImageSet has been disposed.');
    }
    final image = _images[atlasPath];
    if (image == null) {
      throw ArgumentError('No image for atlas path: $atlasPath');
    }
    return image;
  }

  /// Disposes every owned [ui.Image]. Idempotent.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (!_ownsImages) {
      return;
    }
    for (final image in _images.values) {
      image.dispose();
    }
  }

  /// Whether this set has been disposed.
  bool get isDisposed => _disposed;
}
