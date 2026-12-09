import 'dialogue_emotion.dart';

/// One spoken line, with the character who says it and its emotional context.
///
/// A line may omit [speaker] and [emotion]; the [DialogueSequence] then falls
/// back to its default speaker, and the presentation layer reads the emotion
/// from the words. Pure Dart: no Flutter, asset or feature imports.
final class DialogueLine {
  DialogueLine({required String text, String? speaker, this.emotion})
    : text = text.trim(),
      speaker = _normalize(speaker) {
    if (this.text.isEmpty) {
      throw ArgumentError.value(text, 'text', 'must not be empty');
    }
  }

  /// Words shown in the dialogue box.
  final String text;

  /// Display name of the speaker, or `null` to use the sequence default.
  final String? speaker;

  /// Authored emotional context, or `null` to read it from [text].
  final DialogueEmotion? emotion;

  static String? _normalize(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
