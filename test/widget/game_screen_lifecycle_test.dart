import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/app/router/app_router.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

/// Pumps past the route transition, the content provider and the engine load.
Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
}

void main() {
  testWidgets('navigating away disposes the engine and returning creates one', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final definition = WorldDefinition(
      id: 'lifecycle-world',
      bounds: WorldBounds.centered(width: 600, height: 300),
      spawnPoint: const WorldPoint(x: 0, y: 0),
    );
    final router = createAppRouter();
    addTearDown(router.dispose);

    // The screen mounts twice, so each visit gets resources it owns alone:
    // reusing one set would hand the second game images the first disposed.
    final firstResources = (await tester.runAsync(loadProtagonistResources))!;
    final firstTurinResources = (await tester.runAsync(loadTurinResources))!;
    final secondResources = (await tester.runAsync(loadProtagonistResources))!;
    final secondTurinResources = (await tester.runAsync(loadTurinResources))!;
    final protagonistLoader = StubCharacterAnimationResourcesLoader([
      firstResources,
      firstTurinResources,
      secondResources,
      secondTurinResources,
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          worldDefinitionRepositoryProvider.overrideWithValue(
            _StubWorldDefinitionRepository(definition),
          ),
          characterAnimationResourcesLoaderProvider.overrideWithValue(
            protagonistLoader,
          ),
          gameEventBusProvider.overrideWithValue(eventBus),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    router.go(AppRoutes.game);
    await _settleRoute(tester);

    final firstGame = tester
        .widget<GameWidget<EchoesGame>>(find.byType(GameWidget<EchoesGame>))
        .game!;
    expect(firstGame.isAttached, isTrue);
    expect(firstGame.isLoaded, isTrue);
    expect(find.text('ENGINE READY'), findsOneWidget);

    // Leave the screen: the game widget is removed, so Flame detaches the
    // engine and the screen state cancels its event subscription.
    router.go(AppRoutes.home);
    await _settleRoute(tester);

    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(firstGame.isAttached, isFalse);
    expect(find.text('ENGINE READY'), findsNothing);

    // Events emitted while the screen is gone have no consumer and must not
    // resurrect the old engine or its UI.
    eventBus.emit(const GameReady());
    eventBus.emit(const GameLoadFailed(message: 'ignored after navigation'));
    await tester.pump();
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(find.text('ENGINE FAILED TO START'), findsNothing);
    expect(firstGame.isAttached, isFalse);

    router.go(AppRoutes.game);
    await _settleRoute(tester);

    final gameWidgets = tester
        .widgetList<GameWidget<EchoesGame>>(find.byType(GameWidget<EchoesGame>))
        .toList();
    expect(gameWidgets, hasLength(1));
    final secondGame = gameWidgets.single.game!;
    expect(secondGame, isNot(same(firstGame)));
    expect(secondGame.isAttached, isTrue);
    expect(secondGame.isLoaded, isTrue);
    expect(firstGame.isAttached, isFalse);
    expect(find.text('ENGINE READY'), findsOneWidget);

    // Unmount the whole app so the second engine is detached before the end.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(secondGame.isAttached, isFalse);
  });
}
