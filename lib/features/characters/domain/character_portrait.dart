import 'character_validation.dart';

/// One static portrait frame, such as a dialogue expression.
///
/// Portraits are deliberately not animations: they reference exactly one frame
/// and expose no playback order.
final class CharacterPortrait {
  CharacterPortrait({
    required this.id,
    required this.atlasPath,
    required String frameKey,
  }) : frameKey = validateCharacterText(frameKey, 'frameKey') {
    validateCharacterText(id, 'id');
    validateCharacterText(atlasPath, 'atlasPath');
  }

  final String id;

  /// Relative asset path of the atlas metadata that owns [frameKey].
  final String atlasPath;

  final String frameKey;

  @override
  String toString() => 'CharacterPortrait($id)';
}
