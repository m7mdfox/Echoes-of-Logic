import 'dart:io';

import 'package:echoes_of_logic/data/serialization/quest_definition_json_codec.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pathmere chapter 1 quest', () {
    late final QuestDefinition definition;

    setUpAll(() {
      final source = File(
        'assets/game_data/quests/pathmere_chapter_1.json',
      ).readAsStringSync();
      const codec = QuestDefinitionJsonCodec();
      definition = codec.decode(source).single;
    });

    test('uses the approved strings and six sequential steps', () {
      expect(definition.id, 'pathmere_chapter_1');
      expect(definition.displayName, 'Pathmere');
      expect(definition.steps, hasLength(6));

      expect(definition.steps[0].id, 'read_welcome_sign');
      expect(definition.steps[0].objective, 'Explore the village');
      expect(definition.steps[1].id, 'talk_to_aster');
      expect(definition.steps[1].objective, 'Speak with Aster');
      expect(definition.steps[2].id, 'talk_to_nia');
      expect(definition.steps[2].objective, 'Speak with Nia');
      expect(definition.steps[3].id, 'defeat_axiom_warden');
      expect(
        definition.steps[3].objective,
        'Stabilize or defeat the Axiom Warden at West Pathmere',
      );
      expect(definition.steps[4].id, 'repair_navigation_station');
      expect(
        definition.steps[4].objective,
        'Repair the Central Navigation Station',
      );
      expect(definition.steps[5].id, 'hear_nias_promise');
      expect(
        definition.steps[5].objective,
        'Speak with Nia about leaving Pathmere',
      );
    });
  });
}
