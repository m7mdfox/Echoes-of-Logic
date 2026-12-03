import 'character_validation.dart';

/// One one-shot reaction animation, such as a charge-up.
///
/// Reactions are a separate category from body animations and portraits: they
/// have no state vocabulary and no loop flag, and they are always driven by
/// explicit playback requests.
final class CharacterReaction {
  CharacterReaction({
    required this.id,
    required this.atlasPath,
    required Iterable<String> frameKeys,
  }) : _frameKeys = List<String>.unmodifiable(frameKeys) {
    validateCharacterText(id, 'id');
    validateCharacterText(atlasPath, 'atlasPath');
    if (_frameKeys.isEmpty) {
      throw ArgumentError.value(frameKeys, 'frameKeys', 'must not be empty');
    }
    for (final key in _frameKeys) {
      validateCharacterText(key, 'frameKeys');
    }
  }

  final String id;

  /// Relative asset path of the atlas metadata that owns [frameKeys].
  final String atlasPath;

  final List<String> _frameKeys;

  /// Explicit playback order, declared by the manifest.
  List<String> get frameKeys => _frameKeys;

  @override
  String toString() => 'CharacterReaction($id)';
}
