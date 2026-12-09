import 'dart:io';

import 'package:echoes_of_logic/app/loaders/asset_scene_loader.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/scene/scene_fade_overlay.dart';
import 'package:echoes_of_logic/game/scene/scene_loader.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _FakeSceneLoader implements SceneLoader {
  _FakeSceneLoader(this.scenes);

  final Map<String, LoadedScene> scenes;
  final List<String> requestedWorldIds = <String>[];

  int callsFor(String worldId) =>
      requestedWorldIds.where((id) => id == worldId).length;

  @override
  Future<LoadedScene> loadScene(String worldId) async {
    requestedWorldIds.add(worldId);
    final scene = scenes[worldId];
    if (scene == null) {
      throw StateError('unexpected scene $worldId');
    }
    return scene;
  }
}

const WorldDefinitionJsonCodec _codec = WorldDefinitionJsonCodec();

WorldDefinition _region(String regionId) =>
    _codec.decode(File(pathmereRegionAssetPaths[regionId]!).readAsStringSync());

Future<EchoesGame> _pumpGame(WidgetTester tester, EchoesGame game) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(home: GameWidget<EchoesGame>(game: game)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return game;
}

/// Drives the fade out, the black-frame swap and the fade back in the same way
/// the engine's own update loop does.
Future<void> _completeTransition(WidgetTester tester, EchoesGame game) async {
  await tester.pump();
  game.update(0.5);
  await tester.pump();
  game.update(0.5);
  await tester.pump();
  game.update(1 / 60);
  await tester.pump();
}

void main() {
  testWidgets(
    'walks Pathmere -> Aster\'s house -> bedroom and back to the doorway',
    (tester) async {
      final village = _region('pathmere_village_1');
      final house = _region('pathmere_aster_house');
      final bedroom = _region('pathmere_aster_room');
      final loader = _FakeSceneLoader(<String, LoadedScene>{
        'pathmere_village_1': LoadedScene(definition: village),
        'pathmere_aster_house': LoadedScene(definition: house),
        'pathmere_aster_room': LoadedScene(definition: bedroom),
      });

      final eventBus = GameEventBus();
      final commandBus = GameCommandBus();
      final events = <GameEvent>[];
      final subscription = eventBus.events.listen(events.add);
      addTearDown(() async {
        await subscription.cancel();
        await eventBus.dispose();
        await commandBus.dispose();
      });

      final guardianResources = await tester.runAsync(loadGuardianResources);
      addTearDown(() => guardianResources?.dispose());

      final game = EchoesGame(
        eventBus: eventBus,
        commandBus: commandBus,
        worldDefinition: village,
        npcResources: <String, CharacterAnimationResources>{
          'guardian': guardianResources!,
          'aster': guardianResources,
        },
        sceneLoader: loader,
        sceneLinks: pathmereSceneLinks,
      );

      await _pumpGame(tester, game);
      final player = game.world.children.whereType<PlayerComponent>().single;
      final overlay = game.camera.viewport.children
          .whereType<SceneFadeOverlay>()
          .single;

      // 1. Standing under the large top-right house offers its door.
      player.position.setValues(618, -280);
      game.update(1 / 60);
      await tester.pump();
      var available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_house_door');
      expect(available.last.promptLabel, 'Enter');
      expect(available.last.isSceneTransition, isTrue);
      expect(available.last.targetRegionId, 'pathmere_aster_house');

      // 2. Entering fades out and begins loading the interior.
      commandBus.send(
        const ActivateInteractionZone(triggerId: 'aster_house_door'),
      );
      await tester.pump();
      game.update(1 / 60);
      expect(loader.requestedWorldIds, <String>['pathmere_aster_house']);
      expect(overlay.opacity, greaterThan(0));
      expect(game.worldDefinition.id, 'pathmere_village_1');

      // A second activation while the fade runs is ignored.
      commandBus.send(
        const ActivateInteractionZone(triggerId: 'aster_house_door'),
      );
      await tester.pump();
      game.update(1 / 60);
      expect(loader.callsFor('pathmere_aster_house'), 1);

      // 3. The swap happens while the screen is black.
      await _completeTransition(tester, game);
      expect(game.worldDefinition.id, 'pathmere_aster_house');
      expect(game.worldBounds.left, closeTo(-158, 1e-9));
      expect(game.worldBounds.top, closeTo(-117.5, 1e-9));
      expect(player.position.x, closeTo(82, 1e-6));
      expect(player.position.y, closeTo(84, 1e-6));
      expect(player.currentFacing, CharacterFacing.up);
      expect(overlay.opacity, 0);

      // The arrival position stands on the exit mat.
      available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_house_exit');
      expect(available.last.promptLabel, 'Exit');
      expect(available.last.targetRegionId, 'pathmere_village_1');

      // 4. The sticker door is the way into the bedroom.
      player.position.setValues(-10, -55);
      game.update(1 / 60);
      await tester.pump();
      available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_bedroom_door');
      expect(available.last.promptLabel, 'Enter');
      expect(available.last.targetRegionId, 'pathmere_aster_room');

      commandBus.send(
        const ActivateInteractionZone(triggerId: 'aster_bedroom_door'),
      );
      await tester.pump();
      game.update(1 / 60);
      expect(loader.requestedWorldIds.last, 'pathmere_aster_room');
      await _completeTransition(tester, game);

      expect(game.worldDefinition.id, 'pathmere_aster_room');
      expect(game.worldBounds.left, closeTo(-157.5, 1e-9));
      expect(game.worldBounds.top, closeTo(-118.5, 1e-9));
      expect(player.position.x, closeTo(-1, 1e-6));
      expect(player.position.y, closeTo(61, 1e-6));
      expect(player.currentFacing, CharacterFacing.up);
      available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_bedroom_exit');
      expect(available.last.promptLabel, 'Exit');
      expect(available.last.targetRegionId, 'pathmere_aster_house');

      // 5. The bedroom exit returns in front of the sticker door.
      commandBus.send(
        const ActivateInteractionZone(triggerId: 'aster_bedroom_exit'),
      );
      await tester.pump();
      game.update(1 / 60);
      expect(loader.requestedWorldIds.last, 'pathmere_aster_house');
      await _completeTransition(tester, game);

      expect(game.worldDefinition.id, 'pathmere_aster_house');
      expect(player.position.x, closeTo(-10, 1e-6));
      expect(player.position.y, closeTo(-56, 1e-6));
      expect(player.currentFacing, CharacterFacing.down);
      // Returning offered the way back in; it did not re-enter automatically.
      available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_bedroom_door');
      expect(game.worldDefinition.id, 'pathmere_aster_house');

      // 6. The house exit returns to the village door.
      player.position.setValues(82, 84);
      game.update(1 / 60);
      await tester.pump();
      available = events.whereType<InteractionAvailable>().toList();
      expect(available.last.triggerId, 'aster_house_exit');

      commandBus.send(
        const ActivateInteractionZone(triggerId: 'aster_house_exit'),
      );
      await tester.pump();
      game.update(1 / 60);
      expect(loader.requestedWorldIds.last, 'pathmere_village_1');
      await _completeTransition(tester, game);

      expect(game.worldDefinition.id, 'pathmere_village_1');
      expect(player.position.x, closeTo(618, 1e-6));
      expect(player.position.y, closeTo(-280, 1e-6));
      expect(player.currentFacing, CharacterFacing.down);

      final regions = events.whereType<RegionChanged>().toList();
      expect(regions.map((event) => event.regionId), <String>[
        'pathmere_village_1',
        'pathmere_aster_house',
        'pathmere_aster_room',
        'pathmere_aster_house',
        'pathmere_village_1',
      ]);
      expect(regions.map((event) => event.displayName), <String?>[
        'Pathmere',
        "Aster's House",
        "Aster's Bedroom",
        "Aster's House",
        'Pathmere',
      ]);

      // The village keeps its own zones after the round trip.
      expect(
        game.worldDefinition.interactionZones.map((zone) => zone.id),
        containsAll(<String>[
          'pathmere_welcome_sign',
          'bakery_door',
          'cafe_door',
          'sans_shop_door',
          'aster_house_door',
        ]),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
