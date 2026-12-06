import 'dart:io';

import 'package:echoes_of_logic/data/serialization/dialogue_sequence_json_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pathmere welcome-sign dialogue parses and mentions the network', () {
    final file = File('assets/game_data/dialogues/pathmere_welcome_sign.json');
    expect(file.existsSync(), isTrue);

    final sequence = const DialogueSequenceJsonCodec().decode(
      file.readAsStringSync(),
    );

    expect(sequence.id, 'pathmere_welcome_sign');
    expect(sequence.speaker, 'Welcome Sign');
    expect(sequence.lines.length, greaterThanOrEqualTo(2));
    expect(
      sequence.lines.any(
        (line) => line.toLowerCase().contains('transport network'),
      ),
      isTrue,
    );
  });
}
