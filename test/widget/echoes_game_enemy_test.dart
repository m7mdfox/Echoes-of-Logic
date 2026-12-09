import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/game/components/overworld_enemy_component.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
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

  WorldDefinition enemyWorld() => WorldDefinition(
    id: 'enemy-probe',
    bounds: WorldBounds.centered(width: 600, height: 400),
    spawnPoint: const WorldPoint(x: 0, y: 0),
    enemyPlacements: <WorldEnemyPlacement>[
      WorldEnemyPlacement(
        id: 'node',
        enemyId: 'watercooler',
        position: const WorldPoint(x: 0, y: 0),
        hitboxSize: WorldSize(width: 36, height: 36),
        displayName: 'Watercooler',
      ),
    ],
  );

  testWidgets('contact reports the encounter exactly once', (tester) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: enemyWorld(),
    );

    await pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;

    // The spawn already overlaps the node, so the first update reports it.
    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>().toList(), hasLength(1));
    expect(
      events.whereType<EnemyEncounterTriggered>().single.placementId,
      'node',
    );

    // Further updates do not re-report while the engagement is open.
    game.update(0);
    await tester.pump();
    game.update(0.1);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>(), hasLength(1));

    await unmountGame(tester);
  });

  testWidgets('restored defeated ids prevent the enemy from spawning', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: enemyWorld(),
      initialDefeatedEnemyIds: const <String>['node'],
    );

    await pumpGame(tester, game);
    expect(game.world.children.whereType<OverworldEnemyComponent>(), isEmpty);
    expect(game.defeatedPlacementIds, contains('node'));

    final player = game.world.children.whereType<PlayerComponent>().single;
    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>(), isEmpty);

    await unmountGame(tester);
  });

  testWidgets('a defeated enemy is removed and stays gone after a swap', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: enemyWorld(),
    );

    await pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;
    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();

    expect(
      game.world.children.whereType<OverworldEnemyComponent>(),
      hasLength(1),
    );

    commandBus.send(
      const ResolveOverworldEnemy(placementId: 'node', defeated: true),
    );
    await tester.pump();

    expect(game.world.children.whereType<OverworldEnemyComponent>(), isEmpty);

    // Re-entering the footprint no longer reports anything.
    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>().toList(), hasLength(1));

    await unmountGame(tester);
  });

  testWidgets('an undefeated enemy re-arms only after the player steps clear', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    final commandBus = GameCommandBus();
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: enemyWorld(),
    );

    await pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;

    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>(), hasLength(1));

    commandBus.send(
      const ResolveOverworldEnemy(placementId: 'node', defeated: false),
    );
    await tester.pump();

    // Still overlapping: no re-trigger.
    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>(), hasLength(1));

    // Step clear of the footprint, then re-enter to re-trigger.
    player.position.setValues(100, 100);
    game.update(0);
    await tester.pump();

    player.position.setValues(0, 0);
    game.update(0);
    await tester.pump();
    expect(events.whereType<EnemyEncounterTriggered>(), hasLength(2));

    await unmountGame(tester);
  });
}
