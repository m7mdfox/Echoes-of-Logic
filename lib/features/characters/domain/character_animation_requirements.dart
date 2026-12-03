import 'body_animation_requirement.dart';
import 'body_animation_state.dart';
import 'character_validation.dart';

/// Minimum animation coverage a character must provide.
///
/// Requirements are a floor, not a closed list: a character may ship more body
/// states, facings, reactions and portraits than required. They are checked
/// when the manifest is constructed.
final class CharacterAnimationRequirements {
  CharacterAnimationRequirements({
    Iterable<BodyAnimationRequirement> bodyRequirements =
        const <BodyAnimationRequirement>[],
    Iterable<String> reactions = const <String>[],
    Iterable<String> portraits = const <String>[],
  }) : _bodyRequirements = List<BodyAnimationRequirement>.unmodifiable(
         bodyRequirements,
       ),
       _reactions = List<String>.unmodifiable(reactions),
       _portraits = List<String>.unmodifiable(portraits) {
    _rejectDuplicateStates();
    _rejectDuplicateValues(_reactions, 'reactions');
    _rejectDuplicateValues(_portraits, 'portraits');
  }

  final List<BodyAnimationRequirement> _bodyRequirements;
  final List<String> _reactions;
  final List<String> _portraits;

  /// One requirement per required body state. Each entry may additionally
  /// require specific facings for that state.
  List<BodyAnimationRequirement> get bodyRequirements => _bodyRequirements;

  /// Required body states, without their facing requirements.
  List<BodyAnimationState> get bodyStates =>
      List<BodyAnimationState>.unmodifiable(
        _bodyRequirements.map((requirement) => requirement.state),
      );

  List<String> get reactions => _reactions;
  List<String> get portraits => _portraits;

  void _rejectDuplicateStates() {
    final seen = <BodyAnimationState>{};
    for (final requirement in _bodyRequirements) {
      if (!seen.add(requirement.state)) {
        throw ArgumentError.value(
          requirement.state.value,
          'bodyStates',
          'must not declare the same state twice',
        );
      }
    }
  }

  void _rejectDuplicateValues(Iterable<String> values, String name) {
    final seen = <String>{};
    for (final value in values) {
      validateCharacterText(value, name);
      if (!seen.add(value)) {
        throw ArgumentError.value(value, name, 'must not contain duplicates');
      }
    }
  }
}
