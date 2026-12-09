import 'dialogue_emotion.dart';
import 'dialogue_line.dart';

/// Immutable, validated dialogue sequence loaded from authored content.
///
/// The model is pure Dart: no Flutter, Flame, `dart:ui`, serialization or other
/// feature imports. A sequence has a default speaker, an ordered list of
/// [DialogueLine]s, and may name one quest step that completing the dialogue
/// advances; the quest is referenced by plain strings so the dialogue domain
/// never depends on the quest feature.
///
/// A sequence can switch speakers between lines. That is how a portrait
/// disappears or changes when someone else starts talking.
final class DialogueSequence {
  /// Builds a single-speaker sequence from plain text lines.
  factory DialogueSequence({
    required String id,
    required String speaker,
    required Iterable<String> lines,
    String? questId,
    String? questStepId,
  }) {
    return DialogueSequence.script(
      id: id,
      speaker: speaker,
      lines: <DialogueLine>[for (final line in lines) DialogueLine(text: line)],
      questId: questId,
      questStepId: questStepId,
    );
  }

  /// Builds a sequence from authored lines.
  ///
  /// [speaker] is the default for lines that do not name one. When it is
  /// omitted, the first line's speaker becomes the default.
  factory DialogueSequence.script({
    required String id,
    String? speaker,
    required Iterable<DialogueLine> lines,
    String? questId,
    String? questStepId,
  }) {
    final linesCopy = List<DialogueLine>.of(lines);
    if (linesCopy.isEmpty) {
      throw ArgumentError.value(lines, 'lines', 'must not be empty');
    }
    final defaultSpeaker = _clean(speaker);
    final entries = <DialogueLine>[];
    for (var index = 0; index < linesCopy.length; index++) {
      final line = linesCopy[index];
      final lineSpeaker = line.speaker ?? defaultSpeaker;
      if (lineSpeaker == null) {
        throw ArgumentError.value(
          line.speaker,
          'speaker',
          'must be set on line $index or on the sequence',
        );
      }
      entries.add(
        DialogueLine(
          text: line.text,
          speaker: lineSpeaker,
          emotion: line.emotion,
        ),
      );
    }
    final resolvedSpeaker = defaultSpeaker ?? entries.first.speaker!;
    if (resolvedSpeaker.isEmpty) {
      throw ArgumentError.value(speaker, 'speaker', 'must not be empty');
    }
    return DialogueSequence._(
      id: id.trim(),
      speaker: resolvedSpeaker,
      entries: List<DialogueLine>.unmodifiable(entries),
      questId: _clean(questId),
      questStepId: _clean(questStepId),
    );
  }

  DialogueSequence._({
    required this.id,
    required this.speaker,
    required List<DialogueLine> entries,
    required this.questId,
    required this.questStepId,
  }) : _entries = entries,
       _lines = List<String>.unmodifiable(<String>[
         for (final entry in entries) entry.text,
       ]) {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if ((questId == null) != (questStepId == null)) {
      throw ArgumentError(
        'questId and questStepId must be provided together',
        'questId',
      );
    }
  }

  /// Stable identity used by interaction zones.
  final String id;

  /// Default display name, also the speaker of the first line.
  final String speaker;

  final List<DialogueLine> _entries;
  final List<String> _lines;

  /// Ordered dialogue lines. Unmodifiable.
  List<String> get lines => _lines;

  /// Ordered authored lines with their speakers and emotions. Unmodifiable.
  List<DialogueLine> get entries => _entries;

  /// Quest advanced when the player reads past the final line, or `null`.
  ///
  /// Always paired with [questStepId]; a manual close never advances it.
  final String? questId;

  /// Step of [questId] completed by finishing this dialogue, or `null`.
  final String? questStepId;

  /// Returns the line at [index]; [RangeError] when it is out of range.
  DialogueLine entryAt(int index) => _entries[index];

  /// Speaker of the line at [index].
  String speakerAt(int index) => _entries[index].speaker ?? speaker;

  /// Authored emotion of the line at [index], or `null`.
  DialogueEmotion? emotionAt(int index) => _entries[index].emotion;

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
