import 'package:echoes_of_logic/core/filters/pegi7_content_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const filter = Pegi7ContentFilter();

  test('blocks profanity', () {
    final verdict = filter.check('this is shit');
    expect(verdict.allowed, isFalse);
    expect(verdict.matchedCategory, 'profanity');
  });

  test('blocks email', () {
    expect(filter.check('email me at a@b.com').allowed, isFalse);
    expect(filter.check('email me at a@b.com').matchedCategory, 'email');
  });

  test('blocks phone', () {
    expect(filter.check('call 123-456-7890').allowed, isFalse);
    expect(filter.check('call 123-456-7890').matchedCategory, 'phone');
  });

  test('blocks url', () {
    expect(filter.check('visit https://example.com').allowed, isFalse);
    expect(filter.check('visit https://example.com').matchedCategory, 'url');
  });

  test('allows clean strategy tip', () {
    final verdict = filter.check('Use loops to solve the puzzle');
    expect(verdict.allowed, isTrue);
  });
}
