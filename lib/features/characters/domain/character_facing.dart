import 'character_validation.dart';

/// Extensible identifier for the direction a body animation faces.
///
/// Like [BodyAnimationState], this is an open vocabulary with the four
/// top-down conventions named for convenience. A body animation may omit its
/// facing entirely, so no universal four-direction requirement exists.
final class CharacterFacing {
  CharacterFacing(String value)
    : value = validateAnimationIdentifier(value, 'facing');

  const CharacterFacing._(this.value);

  static const CharacterFacing down = CharacterFacing._('down');
  static const CharacterFacing left = CharacterFacing._('left');
  static const CharacterFacing right = CharacterFacing._('right');
  static const CharacterFacing up = CharacterFacing._('up');

  final String value;

  @override
  bool operator ==(Object other) =>
      other is CharacterFacing && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'CharacterFacing($value)';
}
