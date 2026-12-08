import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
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

class _NpcFailureLoader implements CharacterAnimationResourcesLoader {
  _NpcFailureLoader({
    required this.protagonist,
    required this.turin,
    required this.guardian,
    required this.aster,
  });

  final CharacterAnimationResources protagonist;
  final CharacterAnimationResources turin;
  final CharacterAnimationResources guardian;
  final CharacterAnimationResources aster;
  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) async {
    calls++;
    return switch (characterId) {
      'protagonist' => protagonist,
      'turin' => turin,
      'guardian' => guardian,
      'aster' => aster,
      _ => throw const ContentFailure(
        'Nia animations could not be loaded.',
        code: 'image_decode_failed',
      ),
    };
  }
}

WorldNpcPlacement _placement(String id, String characterId, double x) {
  return WorldNpcPlacement(
    id: id,
    characterId: characterId,
    position: WorldPoint(x: x, y: -52),
    facing: WorldNpcFacing.down,
    displayHeight: 64,
  );
}

WorldDefinition _world({required List<WorldNpcPlacement> placements}) {
  return WorldDefinition(
    id: 'npc_screen_probe',
    bounds: WorldBounds.centered(width: 1000, height: 1000),
    spawnPoint: const WorldPoint(x: 0, y: 0),
    npcPlacements: placements,
  );
}

Widget _appWith(
  WorldDefinition definition,
  CharacterAnimationResourcesLoader loader,
) {
  return ProviderScope(
    overrides: [
      worldDefinitionRepositoryProvider.overrideWithValue(
        _StubWorldDefinitionRepository(definition),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(loader),
    ],
    child: const MaterialApp(home: GameScreen()),
  );
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void _disposeIfNeeded(CharacterAnimationResources resources) {
  if (!resources.isDisposed) {
    resources.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('loads each unique NPC character once and disposes on unmount', (
    tester,
  ) async {
    final protagonist = (await tester.runAsync(loadProtagonistResources))!;
    final turin = (await tester.runAsync(loadTurinResources))!;
    final guardian = (await tester.runAsync(loadGuardianResources))!;
    final aster = (await tester.runAsync(loadAsterResources))!;
    final nia = (await tester.runAsync(loadNiaResources))!;
    addTearDown(() => _disposeIfNeeded(protagonist));
    addTearDown(() => _disposeIfNeeded(turin));
    addTearDown(() => _disposeIfNeeded(guardian));
    addTearDown(() => _disposeIfNeeded(aster));
    addTearDown(() => _disposeIfNeeded(nia));

    final loader = StubCharacterAnimationResourcesLoader([
      protagonist,
      turin,
      aster,
      nia,
    ]);
    final definition = _world(
      placements: [
        _placement('aster', 'aster', -150),
        _placement('aster_2', 'aster', -100),
        _placement('nia', 'nia', 150),
      ],
    );

    await tester.pumpWidget(_appWith(definition, loader));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byType(GameWidget<EchoesGame>), findsOneWidget);
    expect(loader.calls, 4);
    expect(aster.isDisposed, isFalse);
    expect(nia.isDisposed, isFalse);

    await _unmount(tester);

    expect(aster.isDisposed, isTrue);
    expect(nia.isDisposed, isTrue);
  });

  testWidgets(
    'disposes partially loaded NPC resources when a later NPC fails',
    (tester) async {
      final protagonist = (await tester.runAsync(loadProtagonistResources))!;
      final turin = (await tester.runAsync(loadTurinResources))!;
      final guardian = (await tester.runAsync(loadGuardianResources))!;
      final aster = (await tester.runAsync(loadAsterResources))!;
      addTearDown(() => _disposeIfNeeded(protagonist));
      addTearDown(() => _disposeIfNeeded(turin));
      addTearDown(() => _disposeIfNeeded(guardian));
      addTearDown(() => _disposeIfNeeded(aster));

      final loader = _NpcFailureLoader(
        protagonist: protagonist,
        turin: turin,
        guardian: guardian,
        aster: aster,
      );
      final definition = _world(
        placements: [
          _placement('aster', 'aster', -150),
          _placement('nia', 'nia', 150),
        ],
      );

      await tester.pumpWidget(_appWith(definition, loader));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      expect(loader.calls, 4);
      expect(find.text('WORLD CONTENT FAILED TO LOAD'), findsOneWidget);
      expect(find.text('Nia animations could not be loaded.'), findsOneWidget);
      expect(find.byType(GameWidget<EchoesGame>), findsNothing);
      expect(aster.isDisposed, isTrue);
      expect(protagonist.isDisposed, isTrue);
      expect(turin.isDisposed, isTrue);
    },
  );
}
