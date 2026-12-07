import 'dart:async';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _FakeWorldDefinitionRepository implements WorldDefinitionRepository {
  _FakeWorldDefinitionRepository(this._load);

  final Future<WorldDefinition> Function() _load;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) => _load();
}

/// Loader that never resolves. The tests that stop at the loading or content
/// error state must not start a real asset load under the fake-async zone.
class _PendingCharacterAnimationResourcesLoader
    implements CharacterAnimationResourcesLoader {
  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) =>
      Completer<CharacterAnimationResources>().future;
}

Widget _appWith(
  WorldDefinitionRepository repository, {
  CharacterAnimationResourcesLoader? protagonistLoader,
}) {
  return ProviderScope(
    overrides: [
      worldDefinitionRepositoryProvider.overrideWithValue(repository),
      if (protagonistLoader != null)
        characterAnimationResourcesLoaderProvider.overrideWithValue(
          protagonistLoader,
        ),
    ],
    child: const MaterialApp(home: GameScreen()),
  );
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  testWidgets('shows its loading state without constructing the game', (
    tester,
  ) async {
    final completer = Completer<WorldDefinition>();
    final repository = _FakeWorldDefinitionRepository(() => completer.future);

    await tester.pumpWidget(
      _appWith(
        repository,
        protagonistLoader: _PendingCharacterAnimationResourcesLoader(),
      ),
    );
    await tester.pump();

    expect(find.text('LOADING WORLD'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(find.byTooltip('Back'), findsOneWidget);

    // Complete afterwards and unmount so the test leaves no attached engine.
    completer.complete(
      WorldDefinition(
        id: 'late-world',
        bounds: WorldBounds.centered(width: 400, height: 300),
        spawnPoint: const WorldPoint(x: 0, y: 0),
      ),
    );
    await tester.pump();
    await tester.pump();
    await _unmount(tester);
  });

  testWidgets('shows its content error state without constructing the game', (
    tester,
  ) async {
    const failure = ContentFailure(
      'World asset could not be decoded.',
      code: 'asset_malformed',
    );
    final repository = _FakeWorldDefinitionRepository(
      () async => throw failure,
    );

    await tester.pumpWidget(
      _appWith(
        repository,
        protagonistLoader: _PendingCharacterAnimationResourcesLoader(),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('WORLD CONTENT FAILED TO LOAD'), findsOneWidget);
    expect(find.text(failure.message), findsOneWidget);
    expect(find.text('RETURN HOME'), findsOneWidget);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(find.byTooltip('Back'), findsOneWidget);
  });

  testWidgets('constructs the game with the exact loaded definition', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'loaded-world',
      bounds: WorldBounds.centered(width: 600, height: 300),
      spawnPoint: const WorldPoint(x: 40, y: -30),
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: 100, top: 50, width: 60, height: 40),
      ],
    );
    final repository = _FakeWorldDefinitionRepository(() async => definition);
    // Decoded outside fake async; the screen transfers these to the game.
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    await tester.pumpWidget(
      _appWith(
        repository,
        protagonistLoader: StubCharacterAnimationResourcesLoader([
          resources,
          turinResources,
        ]),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    final gameWidget = tester.widget<GameWidget<EchoesGame>>(
      find.byType(GameWidget<EchoesGame>),
    );
    final game = gameWidget.game!;

    expect(game.worldDefinition, same(definition));
    expect(game.worldBounds.width, closeTo(600, 1e-9));
    expect(game.worldBounds.height, closeTo(300, 1e-9));
    expect(game.solidObstacleBounds, <Rect>[
      const Rect.fromLTWH(100, 50, 60, 40),
    ]);

    final player = game.world.children.whereType<PlayerComponent>().single;
    expect(player.position.x, closeTo(40, 1e-6));
    expect(player.position.y, closeTo(-30, 1e-6));

    expect(find.text('ENGINE READY'), findsOneWidget);

    await _unmount(tester);
  });

  testWidgets('renders only the engine error state when startup fails', (
    tester,
  ) async {
    // Valid domain geometry whose spawn body overlaps a solid, so the engine
    // load path rejects it after content loading has succeeded.
    final definition = WorldDefinition(
      id: 'invalid-spawn-world',
      bounds: WorldBounds.centered(width: 200, height: 200),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      solidAreas: <WorldSolidArea>[
        WorldSolidArea(left: -30, top: -30, width: 60, height: 60),
      ],
    );
    final repository = _FakeWorldDefinitionRepository(() async => definition);
    // Decoded outside fake async; the screen transfers these to the game.
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    await tester.pumpWidget(
      _appWith(
        repository,
        protagonistLoader: StubCharacterAnimationResourcesLoader([
          resources,
          turinResources,
        ]),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('ENGINE FAILED TO START'), findsOneWidget);
    expect(find.text('ENGINE FAILED'), findsOneWidget);
    expect(find.text('ENGINE READY'), findsNothing);
    // Exactly one error presentation: the engine path, not the content path.
    expect(find.text('WORLD CONTENT FAILED TO LOAD'), findsNothing);
    expect(find.text('RETURN HOME'), findsOneWidget);
    expect(find.byType(GameWidget<EchoesGame>), findsOneWidget);

    // GameWidget consumed the load error through its error builder, so no
    // exception escapes into the test framework.
    expect(tester.takeException(), isNull);

    await _unmount(tester);
  });
}
