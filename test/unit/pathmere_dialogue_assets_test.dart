import 'package:echoes_of_logic/data/repositories/asset_dialogue_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pathmere character intro dialogues', () {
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
    });

    test('Nia intro loads with the talk_to_nia quest trigger', () async {
      final sequence = await repository.loadDialogue('nia_intro');

      expect(sequence.id, 'nia_intro');
      expect(sequence.speaker, 'Nia');
      expect(sequence.lines, hasLength(3));
      expect(sequence.questId, 'pathmere_chapter_1');
      expect(sequence.questStepId, 'talk_to_nia');
    });
  });
}
