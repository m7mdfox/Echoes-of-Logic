import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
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

void main() {
  testWidgets('opens the empty inventory, pauses movement, then resumes', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'pathmere_probe',
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      displayName: 'Pathmere',
      objectiveLabel: 'Explore the village',
    );
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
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
        ],
        child: const MaterialApp(home: GameScreen()),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byKey(const Key('overworld-hud')), findsOneWidget);
    expect(find.text('Pathmere — Explore the village'), findsOneWidget);
    expect(find.byKey(const Key('hud-inventory-button')), findsOneWidget);

    eventBus.emit(
      const InteractionAvailable(
        triggerId: 'pathmere_welcome_sign',
        dialogueId: 'pathmere_welcome_sign',
        promptLabel: 'Read sign',
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('interact-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hud-inventory-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('inventory-overlay')), findsOneWidget);
    expect(find.byKey(const Key('inventory-empty-state')), findsOneWidget);
    expect(find.text('YOUR BAG IS EMPTY'), findsOneWidget);
    expect(find.byKey(const Key('overworld-hud')), findsNothing);
    expect(find.byKey(const Key('interact-button')), findsNothing);
    expect(commands, hasLength(1));
    expect((commands.single as SetPlayerMovementEnabled).enabled, isFalse);

    await tester.tap(find.byKey(const Key('inventory-close-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('inventory-overlay')), findsNothing);
    expect(find.byKey(const Key('overworld-hud')), findsOneWidget);
    expect(find.byKey(const Key('interact-button')), findsOneWidget);
    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
