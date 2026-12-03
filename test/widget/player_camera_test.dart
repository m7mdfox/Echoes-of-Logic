import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/game/camera/camera_bounds_behavior.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/world/solid_obstacle.dart';
import 'package:echoes_of_logic/game/world/temporary_ground_grid.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<EchoesGame> pumpGame(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final game = EchoesGame(eventBus: eventBus);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return game;
  }

  Future<void> unmountGame(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('mounts the bounded world, player, obstacles and camera', (
    tester,
  ) async {
    final game = await pumpGame(tester);

    expect(game.isLoaded, isTrue);
    expect(game.world.children.whereType<PlayerComponent>(), hasLength(1));
    expect(game.world.children.whereType<TemporaryGroundGrid>(), hasLength(1));
    expect(game.world.children.whereType<SolidObstacle>(), hasLength(3));
    expect(
      game.camera.viewport.children.whereType<VirtualJoystick>(),
      hasLength(1),
    );
    expect(
      game.camera.viewfinder.children.whereType<CameraBoundsBehavior>(),
      hasLength(1),
    );

    expect(game.worldBounds.width, closeTo(1200, 1e-9));
    expect(game.worldBounds.height, closeTo(900, 1e-9));

    final player = game.world.children.whereType<PlayerComponent>().single;
    expect(player.size.x, closeTo(30, 1e-9));
    expect(player.size.y, closeTo(42, 1e-9));
    expect(player.collisionBody.width, closeTo(18, 1e-9));
    expect(player.collisionBody.height, closeTo(12, 1e-9));
    expect(player.collisionBody.bottom, closeTo(player.position.y + 21, 1e-9));
    expect(
      player.collisionBody.left,
      greaterThanOrEqualTo(game.worldBounds.left),
    );
    expect(
      player.collisionBody.right,
      lessThanOrEqualTo(game.worldBounds.right),
    );
    expect(
      player.collisionBody.top,
      greaterThanOrEqualTo(game.worldBounds.top),
    );
    expect(
      player.collisionBody.bottom,
      lessThanOrEqualTo(game.worldBounds.bottom),
    );

    await unmountGame(tester);
  });

  testWidgets('camera follows the player and clamps at the world edge', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    final player = game.world.children.whereType<PlayerComponent>().single;

    player.position.setValues(500, 0);
    game.update(1 / 60);

    // Zoom 2 on an 800 x 600 viewport shows 400 x 300 world units, so the
    // camera center cannot exceed 600 - 200 = 400 on the X axis.
    expect(game.camera.viewfinder.position.x, closeTo(400, 1e-6));
    expect(game.camera.viewfinder.position.y, closeTo(0, 1e-6));

    await unmountGame(tester);
  });

  testWidgets('joystick stays in viewport space during camera movement', (
    tester,
  ) async {
    final game = await pumpGame(tester);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;

    final before = joystick.position.clone();
    player.position.setValues(500, 0);
    game.update(1 / 60);

    expect(joystick.position.x, closeTo(before.x, 1e-9));
    expect(joystick.position.y, closeTo(before.y, 1e-9));
    expect(game.camera.viewport.children.contains(joystick), isTrue);

    await unmountGame(tester);
  });

  testWidgets('player movement stays inside the world bounds', (tester) async {
    final game = await pumpGame(tester);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;

    player.position.setValues(590, 0);
    joystick.delta.setValues(joystick.knobRadius, 0);
    player.update(1);

    expect(
      player.collisionBody.right,
      lessThanOrEqualTo(game.worldBounds.right + 1e-6),
    );
    expect(
      player.collisionBody.left,
      greaterThanOrEqualTo(game.worldBounds.left - 1e-6),
    );

    await unmountGame(tester);
  });

  testWidgets('player stops at a solid obstacle', (tester) async {
    final game = await pumpGame(tester);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;
    final obstacle = game.solidObstacleBounds.first;

    // Place the feet body just to the left of the obstacle, vertically aligned
    // with it, then push right for a full second.
    player.position.setValues(obstacle.left - 9 - 1, obstacle.center.dy - 15);
    joystick.delta.setValues(joystick.knobRadius, 0);
    player.update(1);

    expect(player.collisionBody.right, lessThanOrEqualTo(obstacle.left));
    expect(player.collisionBody.right, closeTo(obstacle.left, 1e-3));
    expect(player.collisionBody.overlaps(obstacle), isFalse);

    await unmountGame(tester);
  });
}
