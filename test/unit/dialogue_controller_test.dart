import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/features/quests/application/quest_controller.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDialogueRepository implements DialogueRepository {
  _FakeDialogueRepository({this.failure});

  final Object? failure;
  final List<String> requestedIds = <String>[];

  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    requestedIds.add(dialogueId);
    if (failure != null) {
      throw failure!;
    }
    return DialogueSequence(
      id: dialogueId,
      speaker: 'Welcome Sign',
      lines: <String>['First line', 'Second line'],
    );
  }
}

void main() {
  late GameCommandBus commandBus;
  late List<GameCommand> commands;

  Future<void> flushCommands() => Future<void>.delayed(Duration.zero);

  ProviderContainer containerWith(DialogueRepository repository) {
    final container = ProviderContainer(
      overrides: [
        dialogueRepositoryProvider.overrideWithValue(repository),
        gameCommandBusProvider.overrideWithValue(commandBus),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    commandBus = GameCommandBus();
    commands = <GameCommand>[];
    commandBus.commands.listen(commands.add);
  });

  tearDown(() async {
    await commandBus.dispose();
  });

  test(
    'opens dialogue, pauses movement, advances, then resumes on close',
    () async {
      final repository = _FakeDialogueRepository();
      final container = containerWith(repository);
      final controller = container.read(dialogueControllerProvider.notifier);

      expect(container.read(dialogueControllerProvider).value, isNull);

      await controller.open('pathmere_welcome_sign');
      await flushCommands();

      expect(repository.requestedIds, <String>['pathmere_welcome_sign']);
      final session = container.read(dialogueControllerProvider).value;
      expect(session, isNotNull);
      expect(session!.currentLine, 'First line');
      expect(session.isLastLine, isFalse);
      expect(commands, hasLength(1));
      expect((commands.single as SetPlayerMovementEnabled).enabled, isFalse);

      controller.advance();
      expect(
        container.read(dialogueControllerProvider).value!.currentLine,
        'Second line',
      );
      expect(
        container.read(dialogueControllerProvider).value!.isLastLine,
        isTrue,
      );

      controller.close();
      await flushCommands();

      expect(container.read(dialogueControllerProvider).value, isNull);
      expect(commands, hasLength(2));
      expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
    },
  );

  test('advancing on the final line closes the dialogue', () async {
    final container = containerWith(_FakeDialogueRepository());
    final controller = container.read(dialogueControllerProvider.notifier);

    await controller.open('pathmere_welcome_sign');
    controller.advance();
    controller.advance();
    await flushCommands();

    expect(container.read(dialogueControllerProvider).value, isNull);
    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('failed load exposes an error without pausing movement', () async {
    const failure = ContentFailure(
      'Dialogue missing',
      code: 'asset_unavailable',
    );
    final container = containerWith(_FakeDialogueRepository(failure: failure));
    final controller = container.read(dialogueControllerProvider.notifier);

    await controller.open('missing');
    await flushCommands();

    expect(container.read(dialogueControllerProvider).hasError, isTrue);
    expect(commands, isEmpty);
  });

  test('closing dialogue keeps movement paused for another owner', () async {
    final container = containerWith(_FakeDialogueRepository());
    final controller = container.read(dialogueControllerProvider.notifier);
    final gate = container.read(movementGateProvider);

    gate.pause('inventory');
    await controller.open('pathmere_welcome_sign');
    await flushCommands();

    expect(commands, hasLength(1), reason: 'pause is already held');

    controller.close();
    await flushCommands();

    expect(commands, hasLength(1), reason: 'inventory still holds the pause');

    gate.resume('inventory');
    await flushCommands();

    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('close while loading cancels the late load', () async {
    final repository = _FakeDialogueRepository();
    final container = containerWith(repository);
    final controller = container.read(dialogueControllerProvider.notifier);

    final pending = controller.open('pathmere_welcome_sign');
    controller.close();
    await pending;
    await flushCommands();

    expect(container.read(dialogueControllerProvider).value, isNull);
    expect(commands, isEmpty);
  });

  test(
    'advancing past the final line completes the linked quest step',
    () async {
      QuestController? managedQuestController;
      final questRepository = _QuestLinkedDialogueRepository();
      final container = ProviderContainer(
        overrides: [
          dialogueRepositoryProvider.overrideWithValue(questRepository),
          gameCommandBusProvider.overrideWithValue(commandBus),
          questControllerProvider.overrideWith(() {
            managedQuestController ??= QuestController();
            return managedQuestController!;
          }),
        ],
      );
      addTearDown(container.dispose);
      final questController = container.read(questControllerProvider.notifier);
      questController.initialize(<QuestDefinition>[
        QuestDefinition(
          id: 'pathmere_chapter_1',
          displayName: 'Pathmere',
          steps: <QuestStep>[
            QuestStep(
              id: 'read_welcome_sign',
              objective: 'Explore the village',
            ),
          ],
        ),
      ]);

      final controller = container.read(dialogueControllerProvider.notifier);
      await controller.open('pathmere_welcome_sign');
      await flushCommands();

      controller.advance();
      controller.advance();
      await flushCommands();

      expect(container.read(dialogueControllerProvider).value, isNull);
      expect(
        questController.state.progressFor('pathmere_chapter_1')!.status.name,
        'completed',
      );
    },
  );

  test('closing early does not complete the linked quest step', () async {
    QuestController? managedQuestController;
    final questRepository = _QuestLinkedDialogueRepository();
    final container = ProviderContainer(
      overrides: [
        dialogueRepositoryProvider.overrideWithValue(questRepository),
        gameCommandBusProvider.overrideWithValue(commandBus),
        questControllerProvider.overrideWith(() {
          managedQuestController ??= QuestController();
          return managedQuestController!;
        }),
      ],
    );
    addTearDown(container.dispose);
    final questController = container.read(questControllerProvider.notifier);
    questController.initialize(<QuestDefinition>[
      QuestDefinition(
        id: 'pathmere_chapter_1',
        displayName: 'Pathmere',
        steps: <QuestStep>[
          QuestStep(id: 'read_welcome_sign', objective: 'Explore the village'),
        ],
      ),
    ]);

    final controller = container.read(dialogueControllerProvider.notifier);
    await controller.open('pathmere_welcome_sign');
    await flushCommands();

    controller.close();
    await flushCommands();

    expect(
      questController.state.progressFor('pathmere_chapter_1')!.status.name,
      'active',
    );
  });
}

class _QuestLinkedDialogueRepository implements DialogueRepository {
  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    return DialogueSequence(
      id: dialogueId,
      speaker: 'Welcome Sign',
      lines: <String>['First line', 'Second line'],
      questId: 'pathmere_chapter_1',
      questStepId: 'read_welcome_sign',
    );
  }
}
