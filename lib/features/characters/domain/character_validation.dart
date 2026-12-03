final RegExp _identifierPattern = RegExp(r'^[a-z][a-z0-9_]*$');

/// Validates required character text that carries identity, such as ids and
/// frame keys. The original value is returned unchanged.
String validateCharacterText(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'must not be blank');
  }
  return value;
}

/// Validates an extensible animation vocabulary value.
///
/// States and facings are open vocabularies, not enums, so new values can be
/// authored without changing the domain contract. Lowercase snake_case keeps
/// the vocabulary consistent and machine-readable.
String validateAnimationIdentifier(String value, String name) {
  if (!_identifierPattern.hasMatch(value)) {
    throw ArgumentError.value(value, name, 'must be lowercase snake_case');
  }
  return value;
}
