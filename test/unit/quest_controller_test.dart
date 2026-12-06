import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/quests/application/quest_controller.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_progress.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_status.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final single = QuestDefinition(
    id: 'pathmere_chapter_1',
    displayName: 'Pathmere',
    steps: [
      QuestStep(id: 'read_welcome_sign', objective: 'Explore the village'),
    ],
  );
  final multi = QuestDefinition(
    id: 'multi',
    displayName: 'Multi',
    steps: [
      QuestStep(id: 'first', objective: 'Do first'),
      QuestStep(id: 'second', objective: 'Do second'),
    ],
  );

  late ProviderContainer container;
  late QuestController controller;

  ProviderContainer makeContainer() {
    final created = ProviderContainer();
    addTearDown(created.dispose);
    return created;
  }

  setUp(() {
    container = makeContainer();
    controller = container.read(questControllerProvider.notifier);
    controller.initialize([single, multi]);
  });

  test('activates the initial quest on load', () {
    final state = controller.state;
    expect(state.isLoaded, isTrue);
    final progress = state.progressFor('pathmere_chapter_1')!;
    expect(progress.status.name, 'active');
    expect(progress.stepIndex, 0);
    expect(state.activeObjectiveLabel, 'Explore the village');
  });

  test('recordObjective completes a one-step quest', () {
    controller.recordObjective('pathmere_chapter_1', 'read_welcome_sign');
    final progress = controller.state.progressFor('pathmere_chapter_1')!;
    expect(progress.status.name, 'completed');
    expect(controller.state.activeObjectiveLabel, isNull);
  });

  test('recordObjective is idempotent for unknown and mismatched steps', () {
    controller.recordObjective('pathmere_chapter_1', 'wrong_step');
    expect(
      controller.state.progressFor('pathmere_chapter_1')!.status.name,
      'active',
    );

    controller.recordObjective('no_such_quest', 'read_welcome_sign');
    expect(
      controller.state.progressFor('pathmere_chapter_1')!.status.name,
      'active',
    );

    controller.recordObjective('pathmere_chapter_1', 'read_welcome_sign');
    controller.recordObjective('pathmere_chapter_1', 'read_welcome_sign');
    expect(
      controller.state.progressFor('pathmere_chapter_1')!.status.name,
      'completed',
    );
  });

  test('recordObjective advances a multi-step quest across two calls', () {
    final c = makeContainer();
    final multiController = c.read(questControllerProvider.notifier);
    multiController.initialize(
      [multi],
      restoredProgress: [
        QuestProgress(
          questId: 'multi',
          status: QuestStatus.active,
          stepIndex: 0,
        ),
      ],
    );

    expect(multiController.state.activeObjectiveLabel, 'Do first');
    multiController.recordObjective('multi', 'first');
    expect(multiController.state.progressFor('multi')!.stepIndex, 1);
    expect(multiController.state.activeObjectiveLabel, 'Do second');
    multiController.recordObjective('multi', 'second');
    expect(
      multiController.state.progressFor('multi')!.status.name,
      'completed',
    );
    expect(multiController.state.activeObjectiveLabel, isNull);
  });

  test('reset re-activates the initial quest', () {
    controller.recordObjective('pathmere_chapter_1', 'read_welcome_sign');
    expect(
      controller.state.progressFor('pathmere_chapter_1')!.status.name,
      'completed',
    );

    controller.reset();
    expect(
      controller.state.progressFor('pathmere_chapter_1')!.status.name,
      'active',
    );
    expect(controller.state.activeObjectiveLabel, 'Explore the village');
  });

  test('restored progress is applied and wins over auto-activation', () {
    final c = makeContainer();
    final rc = c.read(questControllerProvider.notifier);
    rc.initialize(
      [single],
      restoredProgress: [
        QuestProgress(
          questId: 'pathmere_chapter_1',
          status: QuestStatus.completed,
          stepIndex: 0,
        ),
      ],
    );
    expect(
      rc.state.progressFor('pathmere_chapter_1')!.status.name,
      'completed',
    );
    expect(rc.state.activeObjectiveLabel, isNull);
  });

  test('drops restored progress with an out-of-bounds step index', () {
    final c = makeContainer();
    final rc = c.read(questControllerProvider.notifier);
    rc.initialize(
      [single],
      restoredProgress: [
        QuestProgress(
          questId: 'pathmere_chapter_1',
          status: QuestStatus.active,
          stepIndex: 99,
        ),
      ],
    );
    expect(rc.state.progressFor('pathmere_chapter_1')!.status.name, 'active');
    expect(rc.state.progressFor('pathmere_chapter_1')!.stepIndex, 0);
  });
}
