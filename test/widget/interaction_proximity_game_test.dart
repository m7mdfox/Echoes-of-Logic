import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewportSize = Size(800, 600);

  Future<void> pumpGame(WidgetTester tester, EchoesGame game) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> unmountGame(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('emits availability only on zone transitions', (tester) async {
    final events = <GameEvent>[];
    final eventBus = GameEventBus();
    final eventSubscription = eventBus.events.listen(events.add);
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await eventSubscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final definition = WorldDefinition(
      id: 'proximity-world',
      bounds: WorldBounds.centered(width: 600, height: 400),
      spawnPoint: const WorldPoint(x: 200, y: 0),
      interactionZones: <WorldInteractionZone>[
        WorldInteractionZone(
          id: 'sign',
          bounds: WorldBounds(left: -50, top: -50, right: 50, bottom: 50),
          dialogueId: 'sign-dialogue',
          promptLabel: 'Read sign',
        ),
      ],
    );
    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: definition,
    );

    await pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;

    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();

    final available = events.whereType<InteractionAvailable>().toList();
    expect(available, hasLength(1));
    expect(available.single.triggerId, 'sign');
    expect(available.single.dialogueId, 'sign-dialogue');
    expect(available.single.promptLabel, 'Read sign');

    game.update(0);
    await tester.pump();
    expect(events.whereType<InteractionAvailable>(), hasLength(1));

    player.position.setValues(200, 0);
    game.update(0);
    await tester.pump();

    final unavailable = events.whereType<InteractionUnavailable>().toList();
    expect(unavailable, hasLength(1));
    expect(unavailable.single.triggerId, 'sign');

    await unmountGame(tester);
  });

  testWidgets('command gates player input and resumes it', (tester) async {
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final definition = WorldDefinition(
      id: 'movement-gate-world',
      bounds: WorldBounds.centered(width: 600, height: 400),
      spawnPoint: const WorldPoint(x: 0, y: 0),
    );
    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: definition,
    );

    await pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;

    player.position.setValues(0, 0);

    commandBus.send(const SetPlayerMovementEnabled(enabled: false));
    await tester.pump();
    joystick.delta.setValues(joystick.knobRadius, 0);
    player.update(1);
    expect(player.position.x, closeTo(0, 1e-6));

    commandBus.send(const SetPlayerMovementEnabled(enabled: true));
    await tester.pump();
    joystick.delta.setValues(joystick.knobRadius, 0);
    player.update(1);
    expect(player.position.x, greaterThan(0));

    await unmountGame(tester);
  });
}
