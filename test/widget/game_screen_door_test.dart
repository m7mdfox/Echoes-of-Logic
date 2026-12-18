import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:echoes_of_logic/game/scene/scene_loader.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

const String _worldId = 'pathmere_door_probe';
const String _interiorId = 'pathmere_bakery_probe';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

class _StubSceneLoader implements SceneLoader {
  _StubSceneLoader(this.scenes);

  final Map<String, WorldDefinition> scenes;
  final List<String> requestedWorldIds = <String>[];

  @override
  Future<LoadedScene> loadScene(String worldId) async {
    requestedWorldIds.add(worldId);
    final definition = scenes[worldId];
    if (definition == null) {
      throw StateError('unexpected scene $worldId');
    }
    return LoadedScene(definition: definition);
  }
}

class _StubDialogueRepository implements DialogueRepository {
  final List<String> requestedIds = <String>[];

  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    requestedIds.add(dialogueId);
    return DialogueSequence(
      id: dialogueId,
      speaker: 'Sign',
      lines: <String>['Welcome to Pathmere.'],
    );
  }
}

WorldDefinition _village({required double spawnX, required double spawnY}) =>
    WorldDefinition(
      id: _worldId,
      bounds: WorldBounds.centered(width: 1200, height: 900),
      spawnPoint: WorldPoint(x: spawnX, y: spawnY),
      displayName: 'Pathmere',
      objectiveLabel: 'Explore the village',
      interactionZones: <WorldInteractionZone>[
        WorldInteractionZone(
          id: 'pathmere_welcome_sign',
          bounds: WorldBounds(left: -400, top: -200, right: -280, bottom: -120),
          dialogueId: 'pathmere_welcome_sign',
          promptLabel: 'Read sign',
        ),
        WorldInteractionZone.scene(
          id: 'bakery_door',
          bounds: WorldBounds(left: 100, top: 100, right: 200, bottom: 160),
          targetRegionId: _interiorId,
          targetEntryPoint: const WorldPoint(x: 0, y: 120),
          promptLabel: 'Enter',
          facing: WorldNpcFacing.up,
        ),
      ],
    );

WorldDefinition _interior() => WorldDefinition(
  id: _interiorId,
  displayName: 'Pathmere Bakery',
  bounds: WorldBounds.centered(width: 600, height: 400),
  spawnPoint: const WorldPoint(x: 0, y: 120),
  interactionZones: <WorldInteractionZone>[
    WorldInteractionZone.scene(
      id: 'bakery_exit',
      bounds: WorldBounds(left: -60, top: 100, right: 60, bottom: 160),
      targetRegionId: _worldId,
      targetEntryPoint: const WorldPoint(x: 150, y: 120),
      promptLabel: 'Exit',
      facing: WorldNpcFacing.down,
    ),
  ],
);

List<QuestDefinition> _quests() => <QuestDefinition>[
  QuestDefinition(
    id: 'pathmere_chapter_1',
    displayName: 'Pathmere',
    steps: <QuestStep>[
      QuestStep(id: 'read_welcome_sign', objective: 'Explore the village'),
    ],
  ),
];

Future<(ProviderContainer, _StubSceneLoader, _StubDialogueRepository)>
_pumpScreen(WidgetTester tester, WorldDefinition world) async {
  final resources = (await tester.runAsync(loadProtagonistResources))!;
  final turinResources = (await tester.runAsync(loadTurinResources))!;
  final eventBus = GameEventBus();
  final commandBus = GameCommandBus();
  final sceneLoader = _StubSceneLoader(<String, WorldDefinition>{
    _interiorId: _interior(),
    _worldId: _village(spawnX: 0, spawnY: 0),
  });
  final dialogueRepository = _StubDialogueRepository();
  addTearDown(() async {
    await eventBus.dispose();
    await commandBus.dispose();
  });

  final container = ProviderContainer(
    overrides: [
      worldDefinitionRepositoryProvider.overrideWithValue(
        _StubWorldDefinitionRepository(world),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        StubCharacterAnimationResourcesLoader([resources, turinResources]),
      ),
      sceneLoaderProvider.overrideWithValue(sceneLoader),
      gameEventBusProvider.overrideWithValue(eventBus),
      gameCommandBusProvider.overrideWithValue(commandBus),
      dialogueRepositoryProvider.overrideWithValue(dialogueRepository),
      saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
      questDefinitionsProvider.overrideWith((ref) async => _quests()),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: GameScreen()),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
  return (container, sceneLoader, dialogueRepository);
}

void main() {
  testWidgets('Enter on a door zone fades into the interior and offers Exit', (
    tester,
  ) async {
    final (container, sceneLoader, _) = await _pumpScreen(
      tester,
      _village(spawnX: 150, spawnY: 120),
    );

    expect(find.byKey(const Key('interact-button')), findsOneWidget);
    expect(find.text('Enter'), findsOneWidget);
    expect(find.text('Pathmere — Explore the village'), findsOneWidget);

    await tester.tap(find.byKey(const Key('interact-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(sceneLoader.requestedWorldIds, <String>[_interiorId]);
    expect(container.read(currentRegionIdProvider), _interiorId);
    expect(find.text('Exit'), findsOneWidget);
    // The HUD names the interior the player is standing in.
    expect(find.text('Pathmere Bakery — Explore the village'), findsOneWidget);
    expect(find.text('Pathmere — Explore the village'), findsNothing);

    // Activating the exit mat returns to the village prompt world.
    await tester.tap(find.byKey(const Key('interact-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(sceneLoader.requestedWorldIds, <String>[_interiorId, _worldId]);
    expect(container.read(currentRegionIdProvider), _worldId);
    expect(find.text('Exit'), findsNothing);
    expect(find.text('Enter'), findsOneWidget);
    // Leaving the interior restores the overworld region name.
    expect(find.text('Pathmere — Explore the village'), findsOneWidget);
    expect(find.text('Pathmere Bakery — Explore the village'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });

  testWidgets('the welcome sign still opens its dialogue', (tester) async {
    final (container, sceneLoader, dialogueRepository) = await _pumpScreen(
      tester,
      _village(spawnX: -340, spawnY: -150),
    );

    expect(find.text('Read sign'), findsOneWidget);

    await tester.tap(find.byKey(const Key('interact-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('dialogue-overlay')), findsOneWidget);
    expect(find.text('Welcome to Pathmere.'), findsOneWidget);
    expect(dialogueRepository.requestedIds, <String>['pathmere_welcome_sign']);
    expect(sceneLoader.requestedWorldIds, isEmpty);
    expect(container.read(currentRegionIdProvider), _worldId);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
