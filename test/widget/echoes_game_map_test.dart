import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

void main() {
  testWidgets('sizes the map sprite from the world bounds', (tester) async {
    final image = (await tester.runAsync(
      () => loadMapImageAsset('assets/maps/regions/pathmere/Village_1.png'),
    ))!;

    final eventBus = GameEventBus();
    addTearDown(() async {
      await eventBus.dispose();
    });

    final game = EchoesGame(eventBus: eventBus, worldMapImage: image);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(game.isLoaded, isTrue);

    final bounds = game.worldDefinition.bounds;
    final sprites = game.world.children.whereType<SpriteComponent>().toList();
    expect(sprites, hasLength(1));
    expect(sprites.single.size.x, closeTo(bounds.width, 1e-9));
    expect(sprites.single.size.y, closeTo(bounds.height, 1e-9));
    expect(sprites.single.position.x, closeTo(bounds.left, 1e-9));
    expect(sprites.single.position.y, closeTo(bounds.top, 1e-9));

    expect(game.children.whereType<TemporaryBackground>(), isEmpty);

    // Unmount triggers disposal.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
