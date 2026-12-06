import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/dodge_simulation.dart';
import 'package:echoes_of_logic/game/combat/dodge_arena_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpArena(WidgetTester tester, DodgeArenaGame game) async {
    await tester.pumpWidget(
      MaterialApp(home: GameWidget<DodgeArenaGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('joystick moves the soul inside the box', (tester) async {
    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final simulation = DodgeSimulation(
      boxWidth: 200,
      boxHeight: 100,
      durationSeconds: 10,
      invulnerabilitySeconds: 0.5,
      projectiles: const <DodgeProjectileSpawn>[],
    );
    final game = DodgeArenaGame(simulation: simulation, eventBus: eventBus);

    await pumpArena(tester, game);
    expect(game.isLoaded, isTrue);

    final gesture = await tester.startGesture(
      Offset(game.joystick.position.x, game.joystick.position.y),
    );
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    game.update(0.1);

    expect(simulation.soulX, greaterThan(0));
    expect(simulation.soulY, closeTo(0, 1e-9));

    for (var i = 0; i < 20; i++) {
      game.update(0.1);
    }
    expect(simulation.soulX, closeTo(93, 1e-9));

    await gesture.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a finished run emits DodgeCompleted with its hits', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
    });
    final simulation = DodgeSimulation(
      boxWidth: 100,
      boxHeight: 100,
      durationSeconds: 0.5,
      invulnerabilitySeconds: 5,
      projectiles: <DodgeProjectileSpawn>[
        DodgeProjectileSpawn(
          spawnTimeSeconds: 0,
          startX: 0,
          startY: 0,
          velocityX: 0,
          velocityY: 0,
          radius: 7,
        ),
      ],
    );
    final game = DodgeArenaGame(simulation: simulation, eventBus: eventBus);

    await pumpArena(tester, game);
    expect(game.isLoaded, isTrue);
    game.update(1);
    await tester.pump();

    final completed = events.whereType<DodgeCompleted>().toList();
    expect(completed, hasLength(1));
    expect(completed.single.hitsTaken, 1);
    expect(simulation.isFinished, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
