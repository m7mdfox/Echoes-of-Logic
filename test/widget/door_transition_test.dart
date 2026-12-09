import 'dart:io';
import 'dart:ui' as ui;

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
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _FakeSceneLoader implements SceneLoader {
  _FakeSceneLoader(this.scenes);

  final Map<String, LoadedScene> scenes;
  final List<String> requestedWorldIds = <String>[];

  int get calls => requestedWorldIds.length;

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

Future<ui.Image> _decodeBakeryMap() async {
  final bytes = File('assets/maps/interiors/bakery.png').readAsBytesSync();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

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

void main() {
  testWidgets('enters the bakery through its door and exits on the mat', (
    tester,
  ) async {
    final bakeryMap = (await tester.runAsync(_decodeBakeryMap))!;
    final guardianResources = (await tester.runAsync(loadGuardianResources))!;
    addTearDown(() {
      if (!guardianResources.isDisposed) {
        guardianResources.dispose();
      }
    });
    final village = _region('pathmere_village_1');
    final bakery = _region('pathmere_bakery');
    final loader = _FakeSceneLoader(<String, LoadedScene>{
      'pathmere_bakery': LoadedScene(definition: bakery, mapImage: bakeryMap),
      'pathmere_village_1': LoadedScene(definition: village),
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

    final game = EchoesGame(
      eventBus: eventBus,
      commandBus: commandBus,
      worldDefinition: village,
      sceneLoader: loader,
      sceneLinks: pathmereSceneLinks,
      npcResources: <String, CharacterAnimationResources>{
        'guardian': guardianResources,
        'aster': guardianResources,
      },
    );

    await _pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final overlay = game.camera.viewport.children
        .whereType<SceneFadeOverlay>()
        .single;

    // Standing at the bakery door publishes the scene prompt.
    player.position.setValues(-369, -148);
    game.update(1 / 60);
    await tester.pump();
    var available = events.whereType<InteractionAvailable>().toList();
    expect(available.last.triggerId, 'bakery_door');
    expect(available.last.promptLabel, 'Enter');
    expect(available.last.isSceneTransition, isTrue);
    expect(available.last.targetRegionId, 'pathmere_bakery');
    expect(available.last.dialogueId, isNull);

    // Activating a dialogue zone does nothing in the engine.
    commandBus.send(
      const ActivateInteractionZone(triggerId: 'pathmere_welcome_sign'),
    );
    await tester.pump();
    game.update(1 / 60);
    expect(loader.calls, 0);
    expect(overlay.opacity, 0);
    expect(game.worldDefinition.id, 'pathmere_village_1');

    // Activating the door fades out and loads the interior.
    commandBus.send(const ActivateInteractionZone(triggerId: 'bakery_door'));
    await tester.pump();
    game.update(1 / 60);
    expect(loader.requestedWorldIds, <String>['pathmere_bakery']);
    expect(overlay.opacity, greaterThan(0));
    expect(game.worldDefinition.id, 'pathmere_village_1');

    // The swap happens while the viewport is black.
    await tester.pump();
    game.update(0.5);
    await tester.pump();
    expect(game.worldDefinition.id, 'pathmere_bakery');
    expect(game.worldBounds.left, closeTo(-155, 1e-9));
    expect(player.position.x, closeTo(0, 1e-6));
    expect(player.position.y, closeTo(60, 1e-6));
    expect(player.currentFacing, CharacterFacing.up);

    // Map art follows the interior bounds instead of a fixed 1600x1200.
    final mapSprite = game.world.children.whereType<SpriteComponent>().single;
    expect(mapSprite.size.x, closeTo(310, 1e-6));
    expect(mapSprite.size.y, closeTo(226, 1e-6));
    expect(mapSprite.position.x, closeTo(-155, 1e-6));
    expect(mapSprite.position.y, closeTo(-113, 1e-6));

    // After the fade-in the arrival mat offers the way out.
    game.update(0.5);
    await tester.pump();
    game.update(1 / 60);
    await tester.pump();
    expect(overlay.opacity, 0);
    available = events.whereType<InteractionAvailable>().toList();
    expect(available.last.triggerId, 'bakery_exit');
    expect(available.last.promptLabel, 'Exit');
    expect(available.last.targetRegionId, 'pathmere_village_1');
    expect(
      events.whereType<InteractionUnavailable>().map(
        (event) => event.triggerId,
      ),
      contains('bakery_door'),
    );

    // Activating the exit mat returns to the exact doorway, facing down.
    commandBus.send(const ActivateInteractionZone(triggerId: 'bakery_exit'));
    await tester.pump();
    game.update(1 / 60);
    expect(loader.requestedWorldIds.last, 'pathmere_village_1');

    await tester.pump();
    game.update(0.5);
    await tester.pump();
    game.update(0.5);
    await tester.pump();

    expect(game.worldDefinition.id, 'pathmere_village_1');
    expect(player.position.x, closeTo(-363, 1e-6));
    expect(player.position.y, closeTo(-140, 1e-6));
    expect(player.currentFacing, CharacterFacing.down);
    final regions = events.whereType<RegionChanged>().toList();
    expect(regions.map((event) => event.regionId), <String>[
      'pathmere_village_1',
      'pathmere_bakery',
      'pathmere_village_1',
    ]);

    // The live labels travel with the region, so the HUD can name the shop the
    // player is standing in and go back to the region name on the way out.
    expect(regions.map((event) => event.displayName), <String?>[
      'Pathmere',
      'Pathmere Bakery',
      'Pathmere',
    ]);
    expect(regions.first.objectiveLabel, 'Explore the village');
    expect(regions[1].objectiveLabel, isNull);
    expect(regions.last.objectiveLabel, 'Explore the village');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
