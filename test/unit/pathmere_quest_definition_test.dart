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

    test('uses the approved strings and one step', () {
      expect(definition.id, 'pathmere_chapter_1');
      expect(definition.displayName, 'Pathmere');
      expect(definition.steps, hasLength(1));
      expect(definition.steps.single.id, 'read_welcome_sign');
      expect(definition.steps.single.objective, 'Explore the village');
    });
  });
}
