import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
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
}
