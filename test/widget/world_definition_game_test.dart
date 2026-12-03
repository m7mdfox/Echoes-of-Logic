import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/world/solid_obstacle.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewportSize = Size(800, 600);

  GameEventBus createEventBus(List<GameEvent> events) {
    final eventBus = GameEventBus();
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
    });
    return eventBus;
  }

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

  testWidgets('boots a non-default world definition end to end', (
    tester,
  ) async {
    final events = <GameEvent>[];
    final eventBus = createEventBus(events);

    final definition = WorldDefinition(
      id: 'widget-test-world',
      bounds: WorldBounds.centered(width: 600, height: 300),
      spawnPoint: const WorldPoint(x: 40, y: -30),
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: 100, top: 50, width: 60, height: 40),
      ],
    );
    final game = EchoesGame(eventBus: eventBus, worldDefinition: definition);

    await pumpGame(tester, game);

    expect(game.isLoaded, isTrue);
    expect(events.whereType<GameReady>(), hasLength(1));
    expect(events.whereType<GameLoadFailed>(), isEmpty);

    // Bounds and solids come from the supplied definition only.
    expect(game.worldBounds.left, closeTo(-300, 1e-9));
    expect(game.worldBounds.top, closeTo(-150, 1e-9));
    expect(game.worldBounds.right, closeTo(300, 1e-9));
    expect(game.worldBounds.bottom, closeTo(150, 1e-9));
    expect(game.solidObstacleBounds, <Rect>[
      const Rect.fromLTWH(100, 50, 60, 40),
    ]);

    final player = game.world.children.whereType<PlayerComponent>().single;
    expect(player.position.x, closeTo(40, 1e-6));
    expect(player.position.y, closeTo(-30, 1e-6));

    // The camera clamps against the supplied bounds: a 600-wide world shows
    // 400 units at zoom 2, so the center cannot pass 300 - 200 = 100.
    player.position.setValues(500, 0);
    game.update(1 / 60);

    expect(game.camera.viewfinder.position.x, closeTo(100, 1e-6));
    expect(game.camera.viewfinder.position.y, closeTo(0, 1e-6));

    // The collision resolver uses the same solid geometry: push right into the
    // custom obstacle and stop at its left edge.
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;
    player.position.setValues(80, 55);
    joystick.delta.setValues(joystick.knobRadius, 0);
    player.update(1);

    expect(player.collisionBody.right, lessThanOrEqualTo(100));
    expect(player.collisionBody.right, closeTo(100, 1e-3));

    await unmountGame(tester);
  });

  testWidgets('rejects a spawn whose collision body overlaps a solid area', (
    tester,
  ) async {
    final events = <GameEvent>[];
    final eventBus = createEventBus(events);

    final definition = WorldDefinition(
      id: 'invalid-spawn-world',
      bounds: WorldBounds.centered(width: 200, height: 200),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: -30, top: -30, width: 60, height: 60),
      ],
    );
    final game = EchoesGame(eventBus: eventBus, worldDefinition: definition);

    await pumpGame(tester, game);

    expect(events.whereType<GameLoadFailed>(), hasLength(1));
    expect(events.whereType<GameReady>(), isEmpty);
    expect(game.world.children.whereType<PlayerComponent>(), isEmpty);
    expect(game.world.children.whereType<SolidObstacle>(), isEmpty);
    expect(game.children.whereType<TemporaryBackground>(), isEmpty);

    // The load path rethrows after announcing the failure, so the engine error
    // surfaces instead of silently presenting an invalid playable world.
    final error = tester.takeException();
    expect(error, isArgumentError);
    expect(error.toString(), contains('collision body'));

    await unmountGame(tester);
  });

  testWidgets('rejects a spawn that only penetrates after Float32 conversion', (
    tester,
  ) async {
    final events = <GameEvent>[];
    final eventBus = createEventBus(events);

    // Flush against the edge in double precision, but the stored Float32
    // position rounds into the solid, so the real body penetrates it.
    const spawnX = 171.000008;
    final edge = (spawnX - 9.0) + 18.0;
    final definition = WorldDefinition(
      id: 'float32-spawn-world',
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: const WorldPoint(x: spawnX, y: 165),
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: edge, top: 120, width: 90, height: 150),
      ],
    );
    final game = EchoesGame(eventBus: eventBus, worldDefinition: definition);

    await pumpGame(tester, game);

    expect(events.whereType<GameLoadFailed>(), hasLength(1));
    expect(events.whereType<GameReady>(), isEmpty);
    expect(game.world.children.whereType<PlayerComponent>(), isEmpty);
    expect(game.world.children.whereType<SolidObstacle>(), isEmpty);

    final error = tester.takeException();
    expect(error, isArgumentError);

    await unmountGame(tester);
  });
}
