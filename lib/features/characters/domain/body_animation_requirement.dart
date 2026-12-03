import 'body_animation_state.dart';
import 'character_facing.dart';

/// Minimum coverage required for one body animation state.
///
/// [facings] lists the directions that must each have their own animation for
/// this state. An empty list still requires the state to exist in at least one
/// animation, in any facing. Additional facings and states are always allowed:
/// requirements are a floor, not a closed list.
final class BodyAnimationRequirement {
  BodyAnimationRequirement({
    required this.state,
    Iterable<CharacterFacing> facings = const <CharacterFacing>[],
  }) : _facings = List<CharacterFacing>.unmodifiable(facings) {
    final seen = <CharacterFacing>{};
    for (final facing in _facings) {
      if (!seen.add(facing)) {
        throw ArgumentError.value(
          facing.value,
          'facings',
          'must not contain duplicates',
        );
      }
    }
  }

  final BodyAnimationState state;

  final List<CharacterFacing> _facings;

  /// Directions that must each be animated for [state].
  List<CharacterFacing> get facings => _facings;

  @override
  String toString() => 'BodyAnimationRequirement(${state.value})';
}
