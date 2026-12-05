/// Immutable, validated dialogue sequence loaded from authored content.
///
/// The model is pure Dart: no Flutter, Flame, `dart:ui`, serialization or other
/// feature imports. A sequence has one speaker and an ordered list of lines.
/// It may also name one quest step that completing the dialogue advances; the
/// quest is referenced by plain strings so the dialogue domain never depends on
/// the quest feature.
final class DialogueSequence {
  DialogueSequence({
    required String id,
    required String speaker,
    required Iterable<String> lines,
    String? questId,
    String? questStepId,
  }) : id = id.trim(),
       speaker = speaker.trim(),
       _lines = List<String>.unmodifiable(lines),
       questId = questId?.trim(),
       questStepId = questStepId?.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.speaker.isEmpty) {
      throw ArgumentError.value(speaker, 'speaker', 'must not be empty');
    }
    if (_lines.isEmpty) {
      throw ArgumentError.value(lines, 'lines', 'must not be empty');
    }
    for (var index = 0; index < _lines.length; index++) {
      if (_lines[index].trim().isEmpty) {
        throw ArgumentError.value(
          _lines[index],
          'lines[$index]',
          'must not be empty',
        );
      }
    }
    if ((this.questId == null) != (this.questStepId == null)) {
      throw ArgumentError(
        'questId and questStepId must be provided together',
        'questId',
      );
    }
    if (this.questId != null && this.questId!.isEmpty) {
      throw ArgumentError.value(questId, 'questId', 'must not be empty');
    }
    if (this.questStepId != null && this.questStepId!.isEmpty) {
      throw ArgumentError.value(
        questStepId,
        'questStepId',
        'must not be empty',
      );
    }
  }

  /// Stable identity used by interaction zones.
  final String id;

  /// Display name of the speaker.
  final String speaker;

  final List<String> _lines;

  /// Ordered dialogue lines. Unmodifiable.
  List<String> get lines => _lines;

  /// Quest advanced when the player reads past the final line, or `null`.
  ///
  /// Always paired with [questStepId]; a manual close never advances it.
  final String? questId;

  /// Step of [questId] completed by finishing this dialogue, or `null`.
  final String? questStepId;
}
