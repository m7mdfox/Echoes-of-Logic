import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stores trimmed identity and unmodifiable lines', () {
    final sequence = DialogueSequence(
      id: '  welcome  ',
      speaker: '  Welcome Sign  ',
      lines: <String>['First line', 'Second line'],
    );

    expect(sequence.id, 'welcome');
    expect(sequence.speaker, 'Welcome Sign');
    expect(sequence.lines, <String>['First line', 'Second line']);
    expect(() => sequence.lines.add('Third line'), throwsUnsupportedError);
  });

  test('rejects blank id, speaker, empty lines and blank lines', () {
    expect(
      () => DialogueSequence(id: '  ', speaker: 'Sign', lines: <String>['Hi']),
      throwsArgumentError,
    );
    expect(
      () => DialogueSequence(id: 'id', speaker: '  ', lines: <String>['Hi']),
      throwsArgumentError,
    );
    expect(
      () => DialogueSequence(id: 'id', speaker: 'Sign', lines: <String>[]),
      throwsArgumentError,
    );
    expect(
      () => DialogueSequence(
        id: 'id',
        speaker: 'Sign',
        lines: <String>['Hi', '   '],
      ),
      throwsArgumentError,
    );
  });
}
