/// Emotional context of a spoken line.
///
/// Content may tag a line with one of these values. When a line carries no
/// tag, [fromText] gives a best-effort reading of the words so the portrait
/// still reacts to the scene. Pure Dart: no Flutter or asset imports.
enum DialogueEmotion {
  neutral('neutral'),
  happy('happy'),
  sad('sad'),
  angry('angry'),
  surprised('surprised'),
  worried('worried'),
  thinking('thinking');

  const DialogueEmotion(this.tag);

  /// Stable content tag and portrait file name.
  final String tag;

  /// Parses an authored tag, accepting the common synonyms used by the art.
  ///
  /// Returns `null` for an unknown tag so the codec can report its JSON path.
  static DialogueEmotion? tryParse(String value) {
    return switch (value.trim().toLowerCase()) {
      'neutral' || 'normal' => neutral,
      'happy' || 'smile' || 'smiling' || 'amazed_happy' => happy,
      'sad' || 'cry' || 'crying' => sad,
      'angry' || 'mad' || 'annoyed' => angry,
      'surprised' || 'amazed' || 'shocked' => surprised,
      'worried' || 'nervous' || 'uneasy' => worried,
      'thinking' || 'thoughtful' || 'curious' => thinking,
      _ => null,
    };
  }

  /// Reads an emotion from plain dialogue text.
  ///
  /// The order matters: strong signals (an exclamation, an explicit worry)
  /// win over generic ones. Authored tags always take precedence, so this is
  /// only the fallback for content that predates the portrait system.
  static DialogueEmotion fromText(String text) {
    final lower = text.toLowerCase();
    bool has(List<String> words) => words.any(lower.contains);

    if (lower.contains('!?') || lower.contains('?!')) {
      return surprised;
    }
    if (has(<String>[
      'wait',
      'what?',
      'no way',
      'suddenly',
      'error',
      'intruder',
    ])) {
      return surprised;
    }
    if (has(<String>['sorry', 'afraid', 'sad', 'lonely', 'alone', 'lost'])) {
      return sad;
    }
    if (has(<String>[
      'worry',
      'worried',
      'careful',
      'danger',
      'fault',
      'corrupt',
      'broken',
      'strange',
      'hard on',
    ])) {
      return worried;
    }
    if (has(<String>['stop', 'never', 'how dare', 'enough', 'fool'])) {
      return angry;
    }
    if (has(<String>[
      'think',
      'suppose',
      'maybe',
      'perhaps',
      'wonder',
      'investigate',
      'method',
      'trace',
      'if you',
    ])) {
      return thinking;
    }
    if (has(<String>[
      'hi',
      'hello',
      'welcome',
      'glad',
      'great',
      'thank',
      'happy',
      'help',
    ])) {
      return happy;
    }
    return neutral;
  }
}
