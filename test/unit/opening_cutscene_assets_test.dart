import 'dart:io';
import 'dart:typed_data';

import 'package:echoes_of_logic/data/serialization/dialogue_sequence_json_codec.dart';
import 'package:echoes_of_logic/features/cutscene/domain/opening_cutscene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('opening cutscene background', () {
    test('uses the existing opening.png at its native 904x384 size', () {
      final file = File('assets/maps/regions/pathmere/opening.png');
      expect(file.existsSync(), isTrue);
      final bytes = file.readAsBytesSync();
      final header = ByteData.sublistView(bytes, 0, 24);
      expect(header.getUint32(16), 904);
      expect(header.getUint32(20), 384);
      expect(
        OpeningCutsceneTimeline.sceneWidth,
        header.getUint32(16).toDouble(),
      );
      expect(
        OpeningCutsceneTimeline.sceneHeight,
        header.getUint32(20).toDouble(),
      );
    });
  });

  group('opening cutscene timeline', () {
    test('keeps both characters on the grass and inside the scene', () {
      for (final progress in <double>[0, 0.25, 0.5, 0.75, 1]) {
        final turinX = OpeningCutsceneTimeline.turinXAt(progress);
        final protagonistX = OpeningCutsceneTimeline.protagonistXAt(progress);
        expect(turinX, inInclusiveRange(0, OpeningCutsceneTimeline.sceneWidth));
        expect(
          protagonistX,
          inInclusiveRange(0, OpeningCutsceneTimeline.sceneWidth),
        );
        expect(protagonistX - turinX, closeTo(110, 1e-9));
        expect(
          OpeningCutsceneTimeline.turinCenterY + 32,
          closeTo(OpeningCutsceneTimeline.groundY, 1e-9),
        );
        expect(
          OpeningCutsceneTimeline.protagonistCenterY + 21,
          closeTo(OpeningCutsceneTimeline.groundY, 1e-9),
        );
        expect(
          OpeningCutsceneTimeline.turinCenterY - 32,
          greaterThan(OpeningCutsceneTimeline.grassTop),
        );
        expect(
          OpeningCutsceneTimeline.protagonistCenterY - 21,
          greaterThan(OpeningCutsceneTimeline.grassTop),
        );
      }
    });

    test('interpolates LEFT together and clamps progress', () {
      expect(
        OpeningCutsceneTimeline.turinXAt(0),
        OpeningCutsceneTimeline.turinStartX,
      );
      expect(
        OpeningCutsceneTimeline.protagonistXAt(0),
        OpeningCutsceneTimeline.protagonistStartX,
      );
      expect(
        OpeningCutsceneTimeline.turinXAt(1),
        OpeningCutsceneTimeline.turinFinalX,
      );
      expect(
        OpeningCutsceneTimeline.protagonistXAt(1),
        OpeningCutsceneTimeline.protagonistFinalX,
      );
      expect(
        OpeningCutsceneTimeline.turinXAt(1.5),
        OpeningCutsceneTimeline.turinFinalX,
      );
      expect(
        OpeningCutsceneTimeline.turinXAt(-0.5),
        OpeningCutsceneTimeline.turinStartX,
      );
      expect(
        OpeningCutsceneTimeline.turinXAt(0.5),
        lessThan(OpeningCutsceneTimeline.turinStartX),
      );
      expect(
        OpeningCutsceneTimeline.protagonistXAt(0.5),
        lessThan(OpeningCutsceneTimeline.protagonistStartX),
      );
    });
  });

  group('opening cutscene dialogue content', () {
    late final dynamic sequence;
    late final String fullText;

    setUpAll(() {
      final file = File('assets/game_data/dialogues/opening_cutscene.json');
      expect(file.existsSync(), isTrue);
      sequence = const DialogueSequenceJsonCodec().decode(
        file.readAsStringSync(),
      );
      fullText = (sequence.lines as List<String>).join(' ').toLowerCase();
    });

    test('parses and uses only the two on-stage speakers', () {
      expect(sequence.id, 'opening_cutscene');
      final speakers = <String>{
        for (final entry in sequence.entries) entry.speaker as String,
      };
      expect(speakers, <String>{'Protagonist', 'Turin'});
      expect(sequence.lines.length, greaterThanOrEqualTo(20));
    });

    test('contains the required conversation beats and terms', () {
      expect(fullText, contains('where... where am i?'));
      expect(fullText, contains('who are you?'));
      expect(fullText, contains('my name is turin'));
      expect(fullText, contains('brought you here'));
      expect(fullText, contains('world of computing'));
      expect(fullText, contains('four guardians'));
      expect(fullText, contains('mysterious villain'));
      expect(fullText, contains('erasure'));
      expect(fullText, contains('corruption'));
      expect(fullText, contains('forgetting'));
      expect(fullText, contains('order kingdom'));
      expect(fullText, contains('logic palace'));
      expect(fullText, contains('cycle forest'));
      expect(fullText, contains('creation factory'));
      expect(fullText, contains('algorithms'));
      expect(fullText, contains('logic and decision making'));
      expect(fullText, contains('loops and repetition'));
      expect(fullText, contains('functions, variables, and data'));
      expect(fullText, contains('rithm'));
      expect(fullText, contains('held captive in the capital'));
      expect(fullText, contains('another world'));
      expect(fullText, contains('curious mind'));
      expect(fullText, contains('fresh perspective'));
      expect(fullText, contains('help restore'));
      expect(fullText, contains('pathmere village'));
      expect(fullText, contains('transportation and navigation network'));
    });

    test('does not invent fates for the other Guardians', () {
      expect(
        fullText,
        contains("i don't know what happened to the others yet"),
      );
      expect(fullText, isNot(contains('destroyed the logic palace')));
      expect(fullText, isNot(contains('cycle forest guardian')));
    });
  });
}
