import 'dart:io';

import 'package:echoes_of_logic/app/loaders/asset_scene_loader.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/scene_edge_link.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/npc_component.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/scene/scene_fade_overlay.dart';
import 'package:echoes_of_logic/game/scene/scene_loader.dart';
import 'package:echoes_of_logic/game/world/solid_obstacle.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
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

WorldDefinition _world({
  required String id,
  required double width,
  required double height,
  required WorldPoint spawn,
  List<WorldSolidArea> solids = const <WorldSolidArea>[],
}) => WorldDefinition(
  id: id,
  bounds: WorldBounds.centered(width: width, height: height),
  spawnPoint: spawn,
  solidAreas: solids,
);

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

Future<void> _unmountGame(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  testWidgets(
    'fades out, swaps worlds at black, fades in and resumes movement',
    (tester) async {
      const entry = WorldPoint(x: 320, y: 0);
      final destinationSolid = WorldSolidArea(
        left: -350,
        top: 180,
        width: 60,
        height: 60,
      );
      final source = _world(
        id: 'village-a',
        width: 600,
        height: 300,
        spawn: const WorldPoint(x: 0, y: 0),
      );
      final destination = _world(
        id: 'village-b',
        width: 800,
        height: 600,
        spawn: const WorldPoint(x: 0, y: 0),
        solids: <WorldSolidArea>[destinationSolid],
      );
      final loader = _FakeSceneLoader(<String, LoadedScene>{
        'village-b': LoadedScene(definition: destination),
      });

      final eventBus = GameEventBus();
      addTearDown(eventBus.dispose);
      final game = EchoesGame(
        eventBus: eventBus,
        worldDefinition: source,
        sceneLoader: loader,
        sceneLinks: const <SceneEdgeLink>[
          SceneEdgeLink(
            fromWorldId: 'village-a',
            edge: SceneEdge.left,
            toWorldId: 'village-b',
            entryPoint: entry,
          ),
        ],
      );

      await _pumpGame(tester, game);
      expect(game.isLoaded, isTrue);

      final player = game.world.children.whereType<PlayerComponent>().single;
      final joystick = game.camera.viewport.children
          .whereType<VirtualJoystick>()
          .single;
      final overlay = game.camera.viewport.children
          .whereType<SceneFadeOverlay>()
          .single;

      // Standing near the left edge but not on it does not transition.
      player.position.setValues(source.bounds.left + 120, 0);
      game.update(1 / 60);
      expect(loader.calls, 0);
      expect(overlay.opacity, 0);

      // Reaching the absolute left boundary starts the fade-out.
      player.position.setValues(source.bounds.left + 9, 0);
      game.update(1 / 60);
      expect(loader.calls, 1);
      expect(loader.requestedWorldIds.single, 'village-b');
      expect(overlay.opacity, greaterThan(0));
      expect(game.worldDefinition.id, 'village-a');

      // Movement is suspended for the transition.
      final lockedX = player.position.x;
      joystick.delta.setValues(joystick.knobRadius, 0);
      player.update(0.5);
      expect(player.position.x, closeTo(lockedX, 1e-6));

      // Flush the destination future, then finish the fade-out. The switch
      // happens while the viewport is fully black.
      await tester.pump();
      game.update(0.5);
      expect(overlay.opacity, 1);
      expect(game.worldDefinition.id, 'village-b');
      expect(game.worldBounds.left, closeTo(-400, 1e-9));
      expect(game.solidObstacleBounds, <Rect>[
        Rect.fromLTWH(
          destinationSolid.left,
          destinationSolid.top,
          destinationSolid.width,
          destinationSolid.height,
        ),
      ]);
      expect(player.position.x, closeTo(entry.x, 1e-6));
      expect(player.position.y, closeTo(entry.y, 1e-6));
      expect(player.currentFacing, CharacterFacing.left);

      // Components added during the swap mount on the next frame, still behind
      // the black overlay.
      await tester.pump();
      expect(game.world.children.whereType<SolidObstacle>(), hasLength(1));
      // Old placeholder art was replaced, not duplicated.
      expect(game.children.whereType<TemporaryBackground>(), hasLength(1));

      // Still locked while the new world fades in.
      final lockedAfterSwitchX = player.position.x;
      joystick.delta.setValues(joystick.knobRadius, 0);
      player.update(0.2);
      expect(player.position.x, closeTo(lockedAfterSwitchX, 1e-6));

      // Fade-in completes: the overlay is transparent and movement resumes.
      game.update(0.5);
      expect(overlay.opacity, 0);
      expect(game.camera.viewfinder.position.x, lessThanOrEqualTo(200 + 1e-6));
      joystick.delta.setValues(joystick.knobRadius, 0);
      player.update(0.2);
      expect(player.position.x, greaterThan(lockedAfterSwitchX));

      // No duplicate transition from the new world.
      game.update(1 / 60);
      expect(loader.calls, 1);
      expect(overlay.opacity, 0);
      joystick.delta.setValues(0, 0);

      await _unmountGame(tester);
    },
  );

  testWidgets('returns through the right boundary without an arrival loop', (
    tester,
  ) async {
    const forwardEntry = WorldPoint(x: 320, y: 0);
    const returnEntry = WorldPoint(x: -200, y: 0);
    final villageA = _world(
      id: 'village-a',
      width: 600,
      height: 300,
      spawn: const WorldPoint(x: 0, y: 0),
    );
    final villageB = _world(
      id: 'village-b',
      width: 800,
      height: 600,
      spawn: const WorldPoint(x: 0, y: 0),
    );
    final loader = _FakeSceneLoader(<String, LoadedScene>{
      'village-b': LoadedScene(definition: villageB),
      'village-a': LoadedScene(definition: villageA),
    });

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: villageA,
      sceneLoader: loader,
      sceneLinks: const <SceneEdgeLink>[
        SceneEdgeLink(
          fromWorldId: 'village-a',
          edge: SceneEdge.left,
          toWorldId: 'village-b',
          entryPoint: forwardEntry,
        ),
        SceneEdgeLink(
          fromWorldId: 'village-b',
          edge: SceneEdge.right,
          toWorldId: 'village-a',
          entryPoint: returnEntry,
        ),
      ],
    );

    await _pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final joystick = game.camera.viewport.children
        .whereType<VirtualJoystick>()
        .single;
    final overlay = game.camera.viewport.children
        .whereType<SceneFadeOverlay>()
        .single;

    // Forward: Village_1 left edge -> Village_2 right-side entrance.
    player.position.setValues(villageA.bounds.left + 9, 0);
    game.update(1 / 60);
    await tester.pump();
    game.update(0.5);
    expect(game.worldDefinition.id, 'village-b');
    expect(player.position.x, closeTo(forwardEntry.x, 1e-6));
    expect(player.currentFacing, CharacterFacing.left);
    game.update(0.5);
    expect(overlay.opacity, 0);

    // Near but not on the right boundary: no transition.
    player.position.setValues(villageB.bounds.right - 9 - 40, 0);
    game.update(1 / 60);
    expect(loader.calls, 1);

    // Reaching the absolute right boundary triggers the reverse transition.
    player.position.setValues(villageB.bounds.right - 9, 0);
    game.update(1 / 60);
    expect(loader.calls, 2);
    expect(loader.requestedWorldIds.last, 'village-a');

    // Movement is suspended while the fade runs.
    final lockedX = player.position.x;
    joystick.delta.setValues(-joystick.knobRadius, 0);
    player.update(0.5);
    expect(player.position.x, closeTo(lockedX, 1e-6));

    await tester.pump();
    game.update(0.5);
    expect(game.worldDefinition.id, 'village-a');
    expect(player.position.x, closeTo(returnEntry.x, 1e-6));
    expect(player.position.y, closeTo(returnEntry.y, 1e-6));
    expect(player.currentFacing, CharacterFacing.right);
    // Arriving away from the left boundary does not retrigger immediately.
    expect(loader.calls, 2);

    // Finish the fade-in and confirm movement works in the returned world.
    game.update(0.5);
    expect(overlay.opacity, 0);
    joystick.delta.setValues(-joystick.knobRadius, 0);
    player.update(0.2);
    expect(player.position.x, lessThan(returnEntry.x));
    game.update(1 / 60);
    expect(loader.calls, 2);
    joystick.delta.setValues(0, 0);

    await _unmountGame(tester);
  });

  testWidgets('keeps the current world when the entrance is blocked', (
    tester,
  ) async {
    final source = _world(
      id: 'village-a',
      width: 600,
      height: 300,
      spawn: const WorldPoint(x: 0, y: 0),
    );
    final blockedDestination = _world(
      id: 'village-b',
      width: 800,
      height: 600,
      spawn: const WorldPoint(x: 0, y: 0),
      solids: <WorldSolidArea>[
        WorldSolidArea(left: -60, top: -60, width: 120, height: 120),
      ],
    );
    final loader = _FakeSceneLoader(<String, LoadedScene>{
      'village-b': LoadedScene(definition: blockedDestination),
    });

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: source,
      sceneLoader: loader,
      sceneLinks: const <SceneEdgeLink>[
        SceneEdgeLink(
          fromWorldId: 'village-a',
          edge: SceneEdge.left,
          toWorldId: 'village-b',
          entryPoint: WorldPoint(x: 0, y: 0),
        ),
      ],
    );

    await _pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;
    final overlay = game.camera.viewport.children
        .whereType<SceneFadeOverlay>()
        .single;

    player.position.setValues(source.bounds.left + 9, 0);
    game.update(1 / 60);
    await tester.pump();
    game.update(0.5);

    // The invalid entrance is rejected: the original world stays active and
    // the view fades back in instead of staying black.
    expect(game.worldDefinition.id, 'village-a');
    expect(player.position.x, closeTo(source.bounds.left + 9, 1e-6));
    expect(overlay.opacity, 1);

    game.update(0.5);
    expect(overlay.opacity, 0);

    // The exit is not retriggered while the player remains on the boundary.
    game.update(1 / 60);
    expect(loader.calls, 1);

    await _unmountGame(tester);
  });

  testWidgets('round-trips the real Pathmere regions with Aster and Nia', (
    tester,
  ) async {
    final guardian = (await tester.runAsync(loadGuardianResources))!;
    final aster = (await tester.runAsync(loadAsterResources))!;
    final nia = (await tester.runAsync(loadNiaResources))!;
    addTearDown(() {
      if (!guardian.isDisposed) {
        guardian.dispose();
      }
      if (!aster.isDisposed) {
        aster.dispose();
      }
      if (!nia.isDisposed) {
        nia.dispose();
      }
    });

    const codec = WorldDefinitionJsonCodec();
    WorldDefinition readRegion(String regionId) => codec.decode(
      File(pathmereRegionAssetPaths[regionId]!).readAsStringSync(),
    );
    final village1 = readRegion('pathmere_village_1');
    final village2 = readRegion('pathmere_village_2');

    final loader = _FakeSceneLoader(<String, LoadedScene>{
      'pathmere_village_1': LoadedScene(definition: village1),
      'pathmere_village_2': LoadedScene(definition: village2),
    });

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(subscription.cancel);

    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: village1,
      sceneLoader: loader,
      sceneLinks: pathmereSceneLinks,
      npcResources: <String, CharacterAnimationResources>{
        'guardian': guardian,
        'aster': aster,
        'nia': nia,
      },
    );

    await _pumpGame(tester, game);
    final player = game.world.children.whereType<PlayerComponent>().single;

    // The outer entrance reports its region and hosts no NPCs.
    expect(
      events.whereType<RegionChanged>().map((event) => event.regionId),
      <String>['pathmere_village_1'],
    );
    expect(game.world.children.whereType<NpcComponent>(), hasLength(2));
    expect(
      game.worldDefinition.interactionZones.map((zone) => zone.id),
      contains('pathmere_welcome_sign'),
    );

    // Leaving through the far-left road enters the station plaza.
    player.position.setValues(village1.bounds.left + 9, 0);
    game.update(1 / 60);
    await tester.pump();
    game.update(0.5);
    await tester.pump();
    game.update(0.5);

    expect(game.worldDefinition.id, 'pathmere_village_2');
    expect(player.position.x, closeTo(720, 1e-6));
    expect(player.position.y, closeTo(0, 1e-6));
    expect(
      events.whereType<RegionChanged>().last.regionId,
      'pathmere_village_2',
    );
    expect(
      game.world.children.whereType<NpcComponent>().length,
      2,
      reason: 'Aster and Nia must be spawned by the scene swap',
    );

    // Aster's zone from the destination region now fires its dialogue.
    player.position.setValues(-90, -100);
    game.update(1 / 60);
    // The bus delivers on a microtask, so the event lands on the next pump.
    await tester.pump();
    final available = events.whereType<InteractionAvailable>().toList();
    expect(available, isNotEmpty);
    expect(available.last.triggerId, 'aster_talk');
    expect(available.last.dialogueId, 'aster_intro');
    expect(available.last.promptLabel, 'Talk');

    // Returning through the right edge restores the outer entrance.
    player.position.setValues(village2.bounds.right - 9, 0);
    game.update(1 / 60);
    await tester.pump();
    game.update(0.5);
    await tester.pump();
    game.update(0.5);

    await tester.pump();
    expect(game.worldDefinition.id, 'pathmere_village_1');
    expect(player.position.x, closeTo(-720, 1e-6));
    expect(game.world.children.whereType<NpcComponent>(), hasLength(2));
    expect(
      events.whereType<InteractionUnavailable>().map(
        (event) => event.triggerId,
      ),
      contains('aster_talk'),
    );
    expect(loader.requestedWorldIds, <String>[
      'pathmere_village_2',
      'pathmere_village_1',
    ]);

    await _unmountGame(tester);
  });
}
