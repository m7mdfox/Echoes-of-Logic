import 'character_animation_requirements.dart';
import 'character_body_animation.dart';
import 'character_facing.dart';
import 'character_portrait.dart';
import 'character_reaction.dart';
import 'character_validation.dart';

/// Format-independent animation contract for one character.
///
/// A manifest declares the character's body animations, reactions and portraits,
/// each referencing atlas metadata by relative path, plus the minimum coverage
/// the character must provide. Construction validates identity uniqueness and
/// requirement coverage; frame references are cross-checked separately by
/// `CharacterAnimationValidator`, because that needs decoded atlas metadata.
///
/// The contract intentionally excludes display height, rendering scale, anchor
/// and visual offset: those are presentation decisions, not content identity.
final class CharacterAnimationManifest {
  CharacterAnimationManifest({
    required this.id,
    required this.requirements,
    Iterable<CharacterBodyAnimation> bodyAnimations =
        const <CharacterBodyAnimation>[],
    Iterable<CharacterReaction> reactions = const <CharacterReaction>[],
    Iterable<CharacterPortrait> portraits = const <CharacterPortrait>[],
  }) : _bodyAnimations = List<CharacterBodyAnimation>.unmodifiable(
         bodyAnimations,
       ),
       _reactions = List<CharacterReaction>.unmodifiable(reactions),
       _portraits = List<CharacterPortrait>.unmodifiable(portraits) {
    validateCharacterText(id, 'id');
    _validateBodyAnimations();
    _rejectDuplicateIds(_reactions.map((reaction) => reaction.id), 'reactions');
    _rejectDuplicateIds(_portraits.map((portrait) => portrait.id), 'portraits');
    _validateCoverage();
  }

  final String id;

  final CharacterAnimationRequirements requirements;

  final List<CharacterBodyAnimation> _bodyAnimations;
  final List<CharacterReaction> _reactions;
  final List<CharacterPortrait> _portraits;

  List<CharacterBodyAnimation> get bodyAnimations => _bodyAnimations;
  List<CharacterReaction> get reactions => _reactions;
  List<CharacterPortrait> get portraits => _portraits;

  void _validateBodyAnimations() {
    _rejectDuplicateIds(
      _bodyAnimations.map((animation) => animation.id),
      'bodyAnimations',
    );
    final seen = <String>{};
    for (final animation in _bodyAnimations) {
      final key = '${animation.state.value}/${animation.facing?.value ?? ''}';
      if (!seen.add(key)) {
        throw ArgumentError.value(
          animation.id,
          'bodyAnimations',
          'must not declare the same state and facing twice',
        );
      }
    }
  }

  void _rejectDuplicateIds(Iterable<String> ids, String name) {
    final seen = <String>{};
    for (final id in ids) {
      if (!seen.add(id)) {
        throw ArgumentError.value(id, name, 'must not contain duplicates');
      }
    }
  }

  void _validateCoverage() {
    for (final requirement in requirements.bodyRequirements) {
      final animations = _bodyAnimations.where(
        (animation) => animation.state == requirement.state,
      );
      if (animations.isEmpty) {
        throw ArgumentError.value(
          requirement.state.value,
          'requirements',
          'required body state has no animation',
        );
      }

      final facings = animations
          .map((animation) => animation.facing)
          .whereType<CharacterFacing>()
          .toSet();
      for (final facing in requirement.facings) {
        if (!facings.contains(facing)) {
          throw ArgumentError.value(
            '${requirement.state.value}/${facing.value}',
            'requirements',
            'required facing has no animation',
          );
        }
      }
    }

    final reactionIds = _reactions.map((reaction) => reaction.id).toSet();
    for (final required in requirements.reactions) {
      if (!reactionIds.contains(required)) {
        throw ArgumentError.value(
          required,
          'requirements',
          'required reaction is missing',
        );
      }
    }

    final portraitIds = _portraits.map((portrait) => portrait.id).toSet();
    for (final required in requirements.portraits) {
      if (!portraitIds.contains(required)) {
        throw ArgumentError.value(
          required,
          'requirements',
          'required portrait is missing',
        );
      }
    }
  }

  @override
  String toString() => 'CharacterAnimationManifest($id)';
}
