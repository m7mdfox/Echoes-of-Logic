import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/game/components/puzzle_station_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final restored in [false, true]) {
    testWidgets(
      restored
          ? 'the station starts repaired when restored'
          : 'the corrupted station switches to repaired in place on command',
      (tester) async {
        final events = GameEventBus();
        final commands = GameCommandBus();
        addTearDown(events.dispose);
        addTearDown(commands.dispose);
        final game = EchoesGame(
          eventBus: events,
          commandBus: commands,
          worldDefinition: WorldDefinition(
            id: 'station-probe',
            bounds: WorldBounds.centered(width: 600, height: 400),
            spawnPoint: const WorldPoint(x: 0, y: 0),
            interactionZones: [
              WorldInteractionZone.puzzle(
                id: 'navigation_station_console',
                puzzleId: navigationStationId,
                promptLabel: 'Repair',
                bounds: WorldBounds(
                  left: -17,
                  top: -128,
                  right: 17,
                  bottom: -100,
                ),
              ),
            ],
          ),
          initialSolvedPuzzleIds: restored
              ? navigationStationPuzzleIds
              : navigationStationPuzzleIds.take(2),
        );
        await tester.pumpWidget(
          MaterialApp(home: GameWidget<EchoesGame>(game: game)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final stations = game.world.children
            .whereType<PuzzleStationComponent>();
        final station = stations.single;
        expect(station.position.x, 0);
        expect(station.position.y, -114);
        expect(station.isRepaired, restored);

        if (!restored) {
          commands.send(const MarkPuzzleSolved('another_puzzle'));
          await tester.pump();
          expect(station.isRepaired, isFalse);
          commands.send(const MarkPuzzleSolved(navigationStationId));
          await tester.pump();
          expect(stations.single, same(station));
          expect(station.isRepaired, isTrue);
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  }
}
