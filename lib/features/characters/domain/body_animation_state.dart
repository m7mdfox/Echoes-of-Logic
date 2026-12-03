import 'character_validation.dart';

/// Extensible identifier for a body animation state such as `idle` or `walk`.
///
/// States are an open vocabulary: [idle] and [walk] are the known values, but
/// any lowercase snake_case identifier can be constructed, so new states
/// (combat, interaction, swimming) do not require a domain change. Nothing in
/// the contract assumes that every state exists in every facing.
final class BodyAnimationState {
  BodyAnimationState(String value)
    : value = validateAnimationIdentifier(value, 'state');

  const BodyAnimationState._(this.value);

  static const BodyAnimationState idle = BodyAnimationState._('idle');
  static const BodyAnimationState walk = BodyAnimationState._('walk');

  final String value;

  @override
  bool operator ==(Object other) =>
      other is BodyAnimationState && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'BodyAnimationState($value)';
}
