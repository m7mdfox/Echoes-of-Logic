import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/world/temporary_ground_grid.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('mounts the player, joystick and ground reference', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final game = EchoesGame(eventBus: eventBus);
    addTearDown(eventBus.dispose);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(game.isLoaded, isTrue);
    expect(game.world.children.whereType<PlayerComponent>(), hasLength(1));
    expect(game.world.children.whereType<TemporaryGroundGrid>(), hasLength(1));
    expect(
      game.camera.viewport.children.whereType<VirtualJoystick>(),
      hasLength(1),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('camera follows the player position', (tester) async {
    final eventBus = GameEventBus();
    final game = EchoesGame(eventBus: eventBus);
    addTearDown(eventBus.dispose);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final player = game.world.children.whereType<PlayerComponent>().single;

    player.position.setValues(150, -90);
    game.update(1 / 60);

    expect(game.camera.viewfinder.position.x, closeTo(150, 1e-6));
    expect(game.camera.viewfinder.position.y, closeTo(-90, 1e-6));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
