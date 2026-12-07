import 'dart:core';

/// Result of a client-side moderation check.
final class ModerationVerdict {
  const ModerationVerdict({
    required this.allowed,
    this.warningMessage,
    this.matchedCategory,
  });

  final bool allowed;
  final String? warningMessage;
  final String? matchedCategory;
}

/// Pure-Dart PEGI-7 safety filter matching the backend rules.
final class Pegi7ContentFilter {
  const Pegi7ContentFilter();

  static final RegExp _email = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
    caseSensitive: false,
  );

  static final RegExp _phone = RegExp(
    r'(\+?\d[\d\s\-().]{7,}\d)',
    caseSensitive: false,
  );

  static final RegExp _url = RegExp(
    r'(https?://|www\.)\S+',
    caseSensitive: false,
  );

  static final RegExp _street = RegExp(
    r'\b\d+\s+(\w+\s+)?(street|st|road|rd|avenue|ave|lane|ln|drive|dr|boulevard|blvd|way|court|ct)\b',
    caseSensitive: false,
  );

  static const List<String> _profanity = <String>[
    'damn',
    'hell',
    'shit',
    'fuck',
    'bitch',
    'asshole',
    'bastard',
    'crap',
    'dick',
    'piss',
  ];

  ModerationVerdict check(String text) {
    final lower = text.toLowerCase();
    for (final word in _profanity) {
      final pattern = RegExp(
        '\\b${RegExp.escape(word)}\\b',
        caseSensitive: false,
      );
      if (pattern.hasMatch(lower)) {
        return const ModerationVerdict(
          allowed: false,
          warningMessage: 'Content contains inappropriate language for PEGI 7.',
          matchedCategory: 'profanity',
        );
      }
    }
    if (_email.hasMatch(text)) {
      return const ModerationVerdict(
        allowed: false,
        warningMessage: 'Content must not contain email addresses (PEGI 7).',
        matchedCategory: 'email',
      );
    }
    if (_phone.hasMatch(text)) {
      return const ModerationVerdict(
        allowed: false,
        warningMessage: 'Content must not contain phone numbers (PEGI 7).',
        matchedCategory: 'phone',
      );
    }
    if (_url.hasMatch(text)) {
      return const ModerationVerdict(
        allowed: false,
        warningMessage: 'Content must not contain external links (PEGI 7).',
        matchedCategory: 'url',
      );
    }
    if (_street.hasMatch(text)) {
      return const ModerationVerdict(
        allowed: false,
        warningMessage: 'Content must not contain street addresses (PEGI 7).',
        matchedCategory: 'street_address',
      );
    }
    return const ModerationVerdict(allowed: true);
  }
}
