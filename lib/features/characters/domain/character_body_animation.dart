import 'body_animation_state.dart';
import 'character_facing.dart';
import 'character_validation.dart';

/// One body animation: a state, an optional facing and an explicit frame order.
///
/// The `atlasPath` points at the frame metadata document. Frames are referenced
/// by their atlas keys, in the order they must play; nothing is inferred from
/// frame names or atlas order.
final class CharacterBodyAnimation {
  CharacterBodyAnimation({
    required this.id,
    required this.state,
    required this.atlasPath,
    required Iterable<String> frameKeys,
    this.facing,
    this.loop = true,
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

  /// Stable identity of this animation within the character, for example
  /// `walk_down`.
  final String id;

  final BodyAnimationState state;

  /// Facing this animation shows, or `null` when the animation is not
  /// directional.
  final CharacterFacing? facing;

  /// Relative asset path of the atlas metadata that owns [frameKeys].
  final String atlasPath;

  final List<String> _frameKeys;

  /// Explicit playback order, declared by the manifest.
  List<String> get frameKeys => _frameKeys;

  final bool loop;

  @override
  String toString() => 'CharacterBodyAnimation($id, ${state.value})';
}
