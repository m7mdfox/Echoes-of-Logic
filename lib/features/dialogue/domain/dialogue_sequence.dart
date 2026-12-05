/// Immutable, validated dialogue sequence loaded from authored content.
///
/// The model is pure Dart: no Flutter, Flame, `dart:ui` or serialization
/// imports. A sequence has one speaker and an ordered list of lines.
final class DialogueSequence {
  DialogueSequence({
    required String id,
    required String speaker,
    required Iterable<String> lines,
  }) : id = id.trim(),
       speaker = speaker.trim(),
       _lines = List<String>.unmodifiable(lines) {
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
  }

  /// Stable identity used by interaction zones.
  final String id;

  /// Display name of the speaker.
  final String speaker;

  final List<String> _lines;

  /// Ordered dialogue lines. Unmodifiable.
  List<String> get lines => _lines;
}
