import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

class _StubDialogueRepository implements DialogueRepository {
  final List<String> requestedIds = <String>[];

  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    requestedIds.add(dialogueId);
    return DialogueSequence(
      id: dialogueId,
      speaker: 'Welcome Sign',
      lines: <String>['First line', 'Second line'],
    );
  }
}

void main() {
  testWidgets('shows the interact prompt, advances dialogue, and resumes', (
    tester,
  ) async {
    final definition = createDevelopmentWorldDefinition();
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    final dialogueRepository = _StubDialogueRepository();
    final commands = <GameCommand>[];
    final commandSubscription = commandBus.commands.listen(commands.add);
    addTearDown(() async {
      await commandSubscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          worldDefinitionRepositoryProvider.overrideWithValue(
            _StubWorldDefinitionRepository(definition),
          ),
          characterAnimationResourcesLoaderProvider.overrideWithValue(
            StubCharacterAnimationResourcesLoader([resources, turinResources]),
          ),
          gameEventBusProvider.overrideWithValue(eventBus),
          gameCommandBusProvider.overrideWithValue(commandBus),
          dialogueRepositoryProvider.overrideWithValue(dialogueRepository),
        ],
        child: const MaterialApp(home: GameScreen()),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    eventBus.emit(
      const InteractionAvailable(
        triggerId: 'pathmere_welcome_sign',
        dialogueId: 'pathmere_welcome_sign',
        promptLabel: 'Read sign',
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('interact-button')), findsOneWidget);
    expect(find.text('Read sign'), findsOneWidget);

    eventBus.emit(
      const InteractionUnavailable(triggerId: 'pathmere_welcome_sign'),
    );
    await tester.pump();
    expect(find.byKey(const Key('interact-button')), findsNothing);

    eventBus.emit(
      const InteractionAvailable(
        triggerId: 'pathmere_welcome_sign',
        dialogueId: 'pathmere_welcome_sign',
        promptLabel: 'Read sign',
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('interact-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('dialogue-overlay')), findsOneWidget);
    expect(find.text('Welcome Sign'), findsOneWidget);
    expect(find.text('First line'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.byKey(const Key('interact-button')), findsNothing);
    expect(dialogueRepository.requestedIds, <String>['pathmere_welcome_sign']);
    expect(commands, hasLength(1));
    expect((commands.single as SetPlayerMovementEnabled).enabled, isFalse);

    await tester.tap(find.byKey(const Key('dialogue-action-button')));
    await tester.pump();
    expect(find.text('Second line'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('CLOSE'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dialogue-action-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
    expect(find.byKey(const Key('interact-button')), findsOneWidget);
    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
