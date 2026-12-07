import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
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

void main() {
  testWidgets('hosts the Flame engine and reports readiness', (tester) async {
    final definition = createDevelopmentWorldDefinition();
    // Real protagonist assets are decoded outside the fake-async zone; the
    // loader hands them to the screen, which transfers them to the game.
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          worldDefinitionRepositoryProvider.overrideWithValue(
            _StubWorldDefinitionRepository(definition),
          ),
          characterAnimationResourcesLoaderProvider.overrideWithValue(
            StubCharacterAnimationResourcesLoader([resources, turinResources]),
          ),
        ],
        child: const MaterialApp(home: GameScreen()),
      ),
    );

    // Let the content provider resolve, then the game widget mount and the
    // engine finish onLoad.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    final gameWidget = tester.widget<GameWidget<EchoesGame>>(
      find.byType(GameWidget<EchoesGame>),
    );
    expect(gameWidget.game!.worldDefinition, same(definition));
    expect(
      gameWidget.game!.children.whereType<TemporaryBackground>(),
      hasLength(1),
    );
    expect(
      gameWidget.game!.world.children.whereType<PlayerComponent>(),
      hasLength(1),
    );
    expect(
      gameWidget.game!.camera.viewport.children.whereType<VirtualJoystick>(),
      hasLength(1),
    );

    expect(find.text('ENGINE READY'), findsOneWidget);
    expect(find.text('STARTING ENGINE'), findsNothing);

    // Unmount so the Flame game is detached before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
