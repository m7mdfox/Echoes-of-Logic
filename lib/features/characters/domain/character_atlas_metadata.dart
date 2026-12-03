import 'character_atlas_frame.dart';

/// Decoded frame metadata of one character sprite atlas.
///
/// The atlas codec produces this from LibreSprite/Aseprite hash-format JSON
/// without opening the PNG. Key order is the atlas order and is never used to
/// decide playback order: the manifest declares frame order explicitly.
final class CharacterAtlasMetadata {
  CharacterAtlasMetadata({
    required this.imageWidth,
    required this.imageHeight,
    required Map<String, CharacterAtlasFrame> frames,
  }) : _frames = Map<String, CharacterAtlasFrame>.unmodifiable(frames) {
    if (imageWidth <= 0) {
      throw ArgumentError.value(imageWidth, 'imageWidth', 'must be positive');
    }
    if (imageHeight <= 0) {
      throw ArgumentError.value(imageHeight, 'imageHeight', 'must be positive');
    }
    if (_frames.isEmpty) {
      throw ArgumentError.value(frames, 'frames', 'must not be empty');
    }
    for (final entry in _frames.entries) {
      if (entry.key.trim().isEmpty) {
        throw ArgumentError.value(
          entry.key,
          'frames',
          'frame keys must not be blank',
        );
      }
      final frame = entry.value;
      if (frame.right > imageWidth || frame.bottom > imageHeight) {
        throw ArgumentError.value(
          entry.key,
          'frames',
          'frame must fit inside the $imageWidth x $imageHeight atlas',
        );
      }
    }
  }

  final int imageWidth;
  final int imageHeight;

  final Map<String, CharacterAtlasFrame> _frames;

  /// Frame keys in atlas order.
  List<String> get frameKeys => List<String>.unmodifiable(_frames.keys);

  CharacterAtlasFrame? frame(String key) => _frames[key];

  bool containsFrame(String key) => _frames.containsKey(key);

  @override
  String toString() =>
      'CharacterAtlasMetadata($imageWidth x $imageHeight, '
      '${_frames.length} frames)';
}
