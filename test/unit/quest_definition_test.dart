import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_progress.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_status.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  QuestStep step({String id = 'step', String objective = 'Do it'}) =>
      QuestStep(id: id, objective: objective);

  group('QuestStep', () {
    test('validates and trims', () {
      final created = QuestStep(id: '  id  ', objective: '  go  ');
      expect(created.id, 'id');
      expect(created.objective, 'go');
      expect(() => QuestStep(id: '   ', objective: 'go'), throwsArgumentError);
      expect(() => QuestStep(id: 'id', objective: '   '), throwsArgumentError);
    });

    test('compares by value', () {
      expect(
        QuestStep(id: 'a', objective: 'b'),
        QuestStep(id: 'a', objective: 'b'),
      );
      expect(
        QuestStep(id: 'a', objective: 'b'),
        isNot(QuestStep(id: 'a', objective: 'c')),
      );
    });
  });

  group('QuestDefinition', () {
    test('validates id, displayName and steps', () {
      expect(
        () => QuestDefinition(id: '   ', displayName: 'Q', steps: [step()]),
        throwsArgumentError,
      );
      expect(
        () => QuestDefinition(id: 'q', displayName: '   ', steps: [step()]),
        throwsArgumentError,
      );
      expect(
        () => QuestDefinition(id: 'q', displayName: 'Q', steps: const []),
        throwsArgumentError,
      );
    });

    test('rejects duplicate step ids', () {
      expect(
        () => QuestDefinition(
          id: 'q',
          displayName: 'Q',
          steps: [
            step(id: 'a'),
            step(id: 'a'),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('exposes an unmodifiable step list and compares by value', () {
      final created = QuestDefinition(
        id: 'q',
        displayName: 'Q',
        steps: [
          step(id: 'a'),
          step(id: 'b'),
        ],
      );
      expect(() => created.steps.add(step()), throwsUnsupportedError);
      expect(created.indexOfStep('a'), 0);
      expect(created.indexOfStep('missing'), isNull);
      expect(
        QuestDefinition(
          id: 'q',
          displayName: 'Q',
          steps: [
            step(id: 'a'),
            step(id: 'b'),
          ],
        ),
        created,
      );
      expect(
        QuestDefinition(
          id: 'q',
          displayName: 'Q',
          steps: [step(id: 'a')],
        ),
        isNot(created),
      );
    });
  });

  group('QuestProgress', () {
    test('validates identity and index', () {
      expect(
        () => QuestProgress(questId: '  ', status: QuestStatus.active),
        throwsArgumentError,
      );
      expect(
        () => QuestProgress(
          questId: 'q',
          status: QuestStatus.active,
          stepIndex: -1,
        ),
        throwsArgumentError,
      );
    });

    test('compares by value and copies', () {
      final progress = QuestProgress(
        questId: 'q',
        status: QuestStatus.active,
        stepIndex: 1,
      );
      expect(progress.copyWith(status: QuestStatus.completed), isNot(progress));
      expect(
        progress.copyWith(status: QuestStatus.completed).status,
        QuestStatus.completed,
      );
      expect(
        QuestProgress(questId: 'q', status: QuestStatus.active, stepIndex: 1),
        progress,
      );
    });
  });
}
