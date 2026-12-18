import 'package:echoes_of_logic/data/repositories/asset_dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_emotion.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Pathmere dialogues', () {
    final repository = AssetDialogueRepository(
      textSource: const RootBundleAssetTextSource(),
    );

    test('Aster intro loads with the talk_to_aster quest trigger', () async {
      final sequence = await repository.loadDialogue('aster_intro');

      expect(sequence.id, 'aster_intro');
      expect(sequence.speaker, 'Aster');
      expect(sequence.lines, hasLength(3));
      expect(sequence.questId, 'pathmere_chapter_1');
      expect(sequence.questStepId, 'talk_to_aster');
      expect(sequence.entries.map((line) => line.emotion), <DialogueEmotion>[
        DialogueEmotion.worried,
        DialogueEmotion.sad,
        DialogueEmotion.thinking,
      ]);
    });

    test('Nia intro loads with the talk_to_nia quest trigger', () async {
      final sequence = await repository.loadDialogue('nia_intro');

      expect(sequence.id, 'nia_intro');
      expect(sequence.speaker, 'Nia');
      expect(sequence.lines, hasLength(3));
      expect(sequence.questId, 'pathmere_chapter_1');
      expect(sequence.questStepId, 'talk_to_nia');
      expect(sequence.entries.map((line) => line.emotion), <DialogueEmotion>[
        DialogueEmotion.happy,
        DialogueEmotion.happy,
        DialogueEmotion.worried,
      ]);
    });

    test('Turin portrait emotions drive the boss intro', () async {
      final sequence = await repository.loadDialogue('axiom_warden_intro');

      expect(sequence.speaker, 'Turin');
      expect(sequence.entries.map((line) => line.emotion), <DialogueEmotion>[
        DialogueEmotion.worried,
        DialogueEmotion.thinking,
        DialogueEmotion.surprised,
        DialogueEmotion.angry,
        DialogueEmotion.neutral,
      ]);
    });

    test("Nia's Promise loads with the Chapter 1 ending trigger", () async {
      final sequence = await repository.loadDialogue('nias_promise');

      expect(sequence.id, 'nias_promise');
      expect(sequence.speaker, 'Nia');
      expect(sequence.questId, 'pathmere_chapter_1');
      expect(sequence.questStepId, 'hear_nias_promise');
      expect(sequence.lines.join(' '), contains('Holographic Map Device'));
      expect(sequence.lines.last, contains('the capital'));
      expect(sequence.lines.last, contains('Rithm'));
    });
  });
}
