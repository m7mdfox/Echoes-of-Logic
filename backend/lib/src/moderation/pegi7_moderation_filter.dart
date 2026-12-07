import 'dart:core';

/// Result of a moderation check.
class ModerationResult {
  const ModerationResult({required this.allowed, this.reason});

  final bool allowed;
  final String? reason;
}

/// Fast synchronous PEGI-7 profanity & PII filter.
///
/// Blocks profanity, email addresses, phone numbers, street addresses and
/// external URLs. Designed to run in under 500ms.
class Pegi7ModerationFilter {
  const Pegi7ModerationFilter();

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

  ModerationResult check(String text) {
    final lower = text.toLowerCase();

    for (final word in _profanity) {
      // word boundary check
      final pattern = RegExp(
        '\\b${RegExp.escape(word)}\\b',
        caseSensitive: false,
      );
      if (pattern.hasMatch(lower)) {
        return const ModerationResult(
          allowed: false,
          reason: 'Content contains inappropriate language for PEGI 7.',
        );
      }
    }

    if (_email.hasMatch(text)) {
      return const ModerationResult(
        allowed: false,
        reason: 'Content must not contain email addresses (PEGI 7).',
      );
    }

    if (_phone.hasMatch(text)) {
      return const ModerationResult(
        allowed: false,
        reason: 'Content must not contain phone numbers (PEGI 7).',
      );
    }

    if (_url.hasMatch(text)) {
      return const ModerationResult(
        allowed: false,
        reason: 'Content must not contain external links (PEGI 7).',
      );
    }

    if (_street.hasMatch(text)) {
      return const ModerationResult(
        allowed: false,
        reason: 'Content must not contain street addresses (PEGI 7).',
      );
    }

    return const ModerationResult(allowed: true);
  }
}
