import 'dart:ui' as ui;

/// A character's decoded atlas images, keyed by atlas JSON path.
///
/// Owns every [ui.Image] it contains. Callers must call [dispose] when the
/// images are no longer needed; after disposal, [imageFor] throws [StateError].
final class CharacterImageSet {
  CharacterImageSet({
    required Map<String, ui.Image> images,
    required Set<String> expectedPaths,
  }) : _images = Map<String, ui.Image>.unmodifiable(images) {
    if (!_images.keys.toSet().containsAll(expectedPaths) ||
        !expectedPaths.containsAll(_images.keys.toSet())) {
      throw ArgumentError(
        'CharacterImageSet keys must exactly match expected atlas paths. '
        'Expected: $expectedPaths, got: ${_images.keys.toSet()}.',
      );
    }
  }

  final Map<String, ui.Image> _images;
  bool _disposed = false;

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
    for (final image in _images.values) {
      image.dispose();
    }
  }

  /// Whether this set has been disposed.
  bool get isDisposed => _disposed;
}
