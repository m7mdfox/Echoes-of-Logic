import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('loads the placeholder world and announces readiness once', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
    });

    final game = EchoesGame(eventBus: eventBus);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(game.isLoaded, isTrue);

    final backgrounds = game.children.whereType<TemporaryBackground>().toList();
    expect(backgrounds, hasLength(1));
    expect(backgrounds.single.size.x, greaterThan(0));
    expect(backgrounds.single.size.y, greaterThan(0));

    expect(events.whereType<GameReady>(), hasLength(1));
    expect(events.whereType<GameLoadFailed>(), isEmpty);

    // Unmount so the engine detaches before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('spawns at the restored position and reports it once', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      initialPlayerPosition: const WorldPoint(x: 120, y: -60),
    );

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final positions = events.whereType<PlayerPositionChanged>().toList();
    expect(positions, hasLength(1));
    expect(positions.single.x, closeTo(120, 1e-4));
    expect(positions.single.y, closeTo(-60, 1e-4));

    // A stationary world does not spam position reports.
    await tester.pump(const Duration(milliseconds: 300));
    expect(events.whereType<PlayerPositionChanged>(), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'falls back to the authored spawn when the restored one is solid',
    (tester) async {
      final eventBus = GameEventBus();
      final events = <GameEvent>[];
      final subscription = eventBus.events.listen(events.add);
      addTearDown(() async {
        await subscription.cancel();
        await eventBus.dispose();
      });

      final definition = WorldDefinition(
        id: 'restore_probe',
        bounds: WorldBounds.centered(width: 1200, height: 900),
        spawnPoint: const WorldPoint(x: 0, y: 0),
        solidAreas: <WorldSolidArea>[
          WorldSolidArea(left: 200, top: 200, width: 60, height: 60),
        ],
      );
      final game = EchoesGame(
        eventBus: eventBus,
        worldDefinition: definition,
        initialPlayerPosition: const WorldPoint(x: 230, y: 230),
      );

      await tester.pumpWidget(
        MaterialApp(home: GameWidget<EchoesGame>(game: game)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(events.whereType<GameReady>(), hasLength(1));
      final positions = events.whereType<PlayerPositionChanged>().toList();
      expect(positions, hasLength(1));
      expect(positions.single.x, closeTo(0, 1e-4));
      expect(positions.single.y, closeTo(0, 1e-4));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('reports the resting position immediately when movement pauses', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      initialPlayerPosition: const WorldPoint(x: 10, y: 4),
    );

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final before = events.whereType<PlayerPositionChanged>().length;
    expect(before, 1);

    commandBus.send(const SetPlayerMovementEnabled(enabled: false));
    await tester.pump();

    final positions = events.whereType<PlayerPositionChanged>().toList();
    expect(positions, hasLength(2));
    expect(positions.last.x, closeTo(10, 1e-4));
    expect(positions.last.y, closeTo(4, 1e-4));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
