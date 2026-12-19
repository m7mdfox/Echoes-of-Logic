import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/commands/game_command.dart';
import '../core/commands/game_command_bus.dart';
import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import '../features/characters/domain/character_facing.dart';
import '../features/exploration/domain/development_world_definition.dart';
import '../features/exploration/domain/player_spawn_validator.dart';
import '../features/exploration/domain/scene_edge_link.dart';
import '../features/exploration/domain/world_definition.dart';
import '../features/exploration/domain/world_interaction_zone.dart';
import '../features/exploration/domain/world_npc_facing.dart';
import '../features/exploration/domain/world_point.dart';
import '../features/puzzles/domain/navigation_station_sequence.dart';
import 'camera/camera_bounds_behavior.dart';
import 'characters/character_animation_resources.dart';
import 'collision/player_collision_resolver.dart';
import 'components/guardian_component.dart';
import 'components/item_pickup_component.dart';
import 'components/npc_component.dart';
import 'components/overworld_enemy_component.dart';
import 'components/player_component.dart';
import 'components/puzzle_station_component.dart';
import 'components/turin_component.dart';
import 'input/virtual_joystick.dart';
import 'interaction/interaction_proximity_tracker.dart';
import 'movement/companion_follow.dart';
import 'movement/player_movement.dart';
import 'scene/scene_fade.dart';
import 'scene/scene_fade_overlay.dart';
import 'scene/scene_loader.dart';
import 'scene/scene_transition.dart';
import 'world/solid_obstacle.dart';
import 'world/temporary_background.dart';
import 'world/temporary_ground_grid.dart';
import 'world/world_bounds.dart';
import 'world/world_geometry.dart';

/// Root Flame game for Echoes of Logic.
///
/// The playable world is described by a [WorldDefinition]; bounds, solid
/// obstacles, camera configuration and the player spawn are all derived from
/// it. When a [SceneLoader] and [SceneEdgeLink]s are supplied, reaching an
/// authored absolute horizontal boundary fades the viewport to black, swaps the
/// world content, and fades back in. The class depends only on
/// application contracts ([GameEventBus], [SceneLoader]), never on Flutter
/// widgets, repositories or databases.
class EchoesGame extends FlameGame {
  EchoesGame({
    required GameEventBus eventBus,
    GameCommandBus? commandBus,
    PlayerMovement playerMovement = const PlayerMovement(),
    WorldDefinition? worldDefinition,
    CharacterAnimationResources? protagonistResources,
    CharacterAnimationResources? turinResources,
    CharacterAnimationResources? guardianResources,
    Map<String, CharacterAnimationResources> npcResources = const {},
    ui.Image? worldMapImage,
    SceneLoader? sceneLoader,
    List<SceneEdgeLink> sceneLinks = const <SceneEdgeLink>[],
    WorldPoint? initialPlayerPosition,
    Iterable<String> initialDefeatedEnemyIds = const <String>[],
    Iterable<String> initialCollectedPickupIds = const <String>[],
    Iterable<String> initialSolvedPuzzleIds = const <String>[],
  }) : _eventBus = eventBus,
       _commandBus = commandBus,
       _playerMovement = playerMovement,
       _worldDefinition = worldDefinition ?? createDevelopmentWorldDefinition(),
       _protagonistResources = protagonistResources,
       _turinResources = turinResources,
       _guardianResources = guardianResources,
       _npcResources = Map<String, CharacterAnimationResources>.of(
         npcResources,
       ),
       _worldMapImage = worldMapImage,
       _initialPlayerPosition = initialPlayerPosition,
       _navigationStationRepaired = isNavigationStationRepaired(
         initialSolvedPuzzleIds,
       ),
       _sceneLoader = sceneLoader,
       _sceneLinks = List<SceneEdgeLink>.unmodifiable(sceneLinks) {
    _configureGeometry(_worldDefinition);
    _defeatedPlacementIds.addAll(
      initialDefeatedEnemyIds.where((id) => id.trim().isNotEmpty),
    );
    _collectedPickupIds.addAll(
      initialCollectedPickupIds.where((id) => id.trim().isNotEmpty),
    );
    _rebuildInteractionTracker();
  }

  static const double _cameraZoom = 2;

  /// Distance from a world boundary (in world units) that counts as reaching
  /// it. The collision resolver keeps the player's feet body flush against the
  /// boundary, so this only absorbs Float32 rounding.
  static const double _edgeContactTolerance = 0.5;

  /// Distance the player must move back from both boundaries before an exit can
  /// trigger again, so a failed scene load cannot retrigger every frame.
  static const double _edgeRearmDistance = 8;

  /// Minimum interval between position reports while walking.
  static const double _positionReportInterval = 0.25;

  /// Minimum distance, in world units, that counts as movement for reporting.
  static const double _positionReportDistance = 1;

  /// Restored position requested by the application, if any.
  final WorldPoint? _initialPlayerPosition;
  Vector2? _lastReportedPosition;
  double _positionReportElapsed = 0;

  /// Validates the player's concrete collision body before the world is built.
  static const PlayerSpawnValidator _spawnValidator = PlayerSpawnValidator();

  final GameEventBus _eventBus;
  final GameCommandBus? _commandBus;
  final PlayerMovement _playerMovement;
  final SceneLoader? _sceneLoader;
  final List<SceneEdgeLink> _sceneLinks;
  final SceneFade _sceneFade = SceneFade();
  final SceneFadeOverlay _fadeOverlay = SceneFadeOverlay();
  final List<Component> _worldArt = <Component>[];
  final List<SolidObstacle> _solidObstacles = <SolidObstacle>[];

  WorldDefinition _worldDefinition;
  late WorldBounds _worldBounds;
  late List<Rect> _solidObstacleBounds;
  late PlayerCollisionResolver _collisionResolver;
  late InteractionProximityTracker _interactionTracker;
  final List<NpcComponent> _npcs = <NpcComponent>[];
  final List<OverworldEnemyComponent> _enemies = <OverworldEnemyComponent>[];
  final List<ItemPickupComponent> _pickups = <ItemPickupComponent>[];
  bool _navigationStationRepaired;
  PuzzleStationComponent? _puzzleStation;

  /// Pickup ids collected in this session or restored from a save.
  final Set<String> _collectedPickupIds = <String>{};

  Set<String> get collectedPickupIds =>
      Set<String>.unmodifiable(_collectedPickupIds);

  /// Placements already removed, by placement id. Seeded from a restore and
  /// kept across scene swaps so defeated enemies stay gone.
  final Set<String> _defeatedPlacementIds = <String>{};

  /// Read-only snapshot of resolved overworld enemy placement ids.
  Set<String> get defeatedPlacementIds =>
      Set<String>.unmodifiable(_defeatedPlacementIds);

  /// The enemy whose battle is currently the application's responsibility, if
  /// any. Contact is not reported again until it is resolved, which is what
  /// stops the trigger from firing every frame while a battle is open.
  String? _engagedPlacementId;

  /// A placement the player must step clear of before it can trigger again.
  ///
  /// Set when a battle ends without defeating the enemy, so a loss or an
  /// abandoned fight cannot immediately re-open the battle on the same spot.
  String? _rearmOnExitPlacementId;
  StreamSubscription<GameCommand>? _commandSubscription;
  bool _movementEnabled = true;
  bool _readyEmitted = false;
  CharacterAnimationResources? _protagonistResources;
  CharacterAnimationResources? _turinResources;
  final Map<String, CharacterAnimationResources> _npcResources;
  ui.Image? _worldMapImage;
  SpriteComponent? _mapSprite;
  PlayerComponent? _player;
  TurinComponent? _turin;
  GuardianComponent? _guardian;
  bool _guardianRecruited = false;
  CharacterAnimationResources? _guardianResources;
  CameraBoundsBehavior? _cameraBoundsBehavior;
  LoadedScene? _pendingScene;
  SceneTransition? _pendingTransition;
  bool _transitionActive = false;
  bool _exitArmed = true;
  bool _movementLocked = false;

  /// The world definition this session plays.
  WorldDefinition get worldDefinition => _worldDefinition;

  /// Authoritative engine-space bounds derived from [worldDefinition].
  WorldBounds get worldBounds => _worldBounds;

  /// Solid obstacle rectangles derived from [worldDefinition], used by
  /// collision and rendering.
  List<Rect> get solidObstacleBounds => _solidObstacleBounds;

  /// Whether the Guardian (Rithm) has been recruited into the party.
  bool get isGuardianRecruited => _guardianRecruited;

  /// Recruits the Guardian into the party. Returns `true` when this call
  /// actually recruited him; repeated calls are ignored.
  bool recruitGuardian() {
    if (_guardianRecruited) {
      return false;
    }
    _guardianRecruited = true;
    // Remove the stationary Guardian NPC from the current village without
    // touching the recruited companion (a different component type).
    for (final npc in List<NpcComponent>.of(_npcs)) {
      if (npc.resources.animationSet.characterId == 'guardian') {
        npc.removeFromParent();
        _npcs.remove(npc);
      }
    }
    final player = _player;
    if (player != null && _guardianResources != null && _turin != null) {
      unawaited(_spawnGuardian(player));
    }
    return true;
  }

  /// The Guardian companion component, once recruited and spawned.
  GuardianComponent? get guardian => _guardian;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    try {
      await super.onLoad();

      // The definition validates itself on construction. The spawn is checked
      // here because it depends on the player collision body, which belongs to
      // the engine layer. The body is read from the component built at the
      // stored Float32 position, so validation sees exactly the geometry the
      // simulation will use. Nothing is added to the world until it passes, and
      // an invalid spawn is never relocated.
      final joystick = VirtualJoystick();
      var spawn = _initialPlayerPosition ?? _worldDefinition.spawnPoint;
      var player = _createPlayer(joystick, spawn);
      if (!_canSpawn(player)) {
        // A restored position can become invalid after the world content
        // changes. Fall back to the authored spawn instead of refusing to load.
        spawn = _worldDefinition.spawnPoint;
        player = _createPlayer(joystick, spawn);
        _validateSpawn(player);
      }
      _player = player;

      _mountWorldArt();

      await camera.viewport.add(joystick);
      await world.add(player);

      if (_turinResources != null) {
        final turinInitial = CompanionFollow.targetBehind(
          player.position,
          player.currentFacing,
        );
        final turin = TurinComponent(
          resources: _turinResources!,
          readProtagonistPosition: () => player.position,
          readProtagonistFacing: () => player.currentFacing,
          collisionResolver: _collisionResolver,
          initialPosition: turinInitial,
        );
        await world.add(turin);
        _turin = turin;
      }

      if (_guardianRecruited && _guardianResources != null && _turin != null) {
        await _spawnGuardian(player);
      }

      _spawnNpcs();
      await _spawnEnemies();
      _spawnPickups();
      _spawnPuzzleStation();

      camera.viewfinder.zoom = _cameraZoom;
      camera.follow(player, snap: true);
      _attachCameraClamp();
      await camera.viewport.add(_fadeOverlay);

      _commandSubscription = _commandBus?.commands.listen(_onCommand);
      _emitPosition(player.position);
      _emitRegion();

      if (!_readyEmitted) {
        _readyEmitted = true;
        _eventBus.emit(const GameReady());
      }
    } catch (error, stackTrace) {
      disposeProtagonistResources();
      disposeTurinResources();
      disposeGuardianResources();
      disposeNpcResources();
      _eventBus.emit(
        const GameLoadFailed(
          message: 'The game engine could not be initialized.',
        ),
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);

    // Detect the exit first so a transition started this frame is advanced and
    // drawn on the same frame.
    _updateSceneExits();

    final fade = _sceneFade;
    fade.update(dt);
    _fadeOverlay.opacity = fade.opacity;

    if (_transitionActive && !fade.isActive) {
      _transitionActive = false;
      _movementLocked = false;
    }

    if (_pendingScene != null && fade.isAwaitingScene) {
      _applyPendingScene();
    }

    final player = _player;
    if (player == null) {
      return;
    }

    _reportPosition(player, dt);
    _updateEnemyContact(player);

    final center = player.collisionBody.center;
    final transition = _interactionTracker.update(
      WorldPoint(x: center.dx, y: center.dy),
    );
    if (!transition.changed) {
      return;
    }

    final current = transition.current;
    final previous = transition.previous;
    if (current != null) {
      _eventBus.emit(
        InteractionAvailable(
          triggerId: current.id,
          dialogueId: current.dialogueId,
          targetRegionId: current.targetRegionId,
          promptLabel: current.promptLabel,
          itemId: current.itemId,
          puzzleId: current.puzzleId,
        ),
      );
    } else if (previous != null) {
      _eventBus.emit(InteractionUnavailable(triggerId: previous.id));
    }
  }

  /// Starts the fade-out when the player's feet body reaches an absolute world
  /// boundary that has an authored exit.
  ///
  /// The check deliberately uses world geometry, not the camera viewport: the
  /// camera stops scrolling before the player reaches the edge, so a viewport
  /// check would trigger too early.
  void _updateSceneExits() {
    final player = _player;
    if (player == null) {
      return;
    }

    final body = player.collisionBody;
    if (!_exitArmed &&
        body.left > _worldBounds.left + _edgeRearmDistance &&
        body.right < _worldBounds.right - _edgeRearmDistance) {
      _exitArmed = true;
    }
    if (_transitionActive || !_exitArmed) {
      return;
    }

    final loader = _sceneLoader;
    if (loader == null) {
      return;
    }

    for (final link in _sceneLinks) {
      if (!link.appliesTo(_worldDefinition.id) ||
          !_hasReachedEdge(link.edge, body)) {
        continue;
      }
      _beginSceneTransition(
        SceneTransition(
          targetWorldId: link.toWorldId,
          entryPoint: link.entryPoint,
          facing: _facingFor(link.edge),
        ),
      );
      return;
    }
  }

  bool _hasReachedEdge(SceneEdge edge, Rect body) => switch (edge) {
    SceneEdge.left => body.left <= _worldBounds.left + _edgeContactTolerance,
    SceneEdge.right => body.right >= _worldBounds.right - _edgeContactTolerance,
  };

  void _beginSceneTransition(SceneTransition transition) {
    final loader = _sceneLoader;
    if (loader == null || _transitionActive) {
      return;
    }
    _transitionActive = true;
    _exitArmed = false;
    _movementLocked = true;
    _pendingTransition = transition;
    _sceneFade.start();
    _loadDestinationScene(loader, transition.targetWorldId);
  }

  /// Loads the destination while the screen fades out, so the switch can happen
  /// immediately once the screen is black.
  Future<void> _loadDestinationScene(SceneLoader loader, String worldId) async {
    try {
      final scene = await loader.loadScene(worldId);
      if (isRemoved) {
        scene.mapImage?.dispose();
        return;
      }
      _pendingScene = scene;
    } catch (_) {
      if (isRemoved) {
        return;
      }
      // A destination that cannot be loaded must not strand the player on a
      // black screen: fade the current world back in and keep playing it.
      _pendingTransition = null;
      _sceneFade.cancel();
    }
  }

  /// Swaps the active world while the viewport is fully black.
  void _applyPendingScene() {
    final scene = _pendingScene!;
    final transition = _pendingTransition;
    _pendingScene = null;
    _pendingTransition = null;

    if (transition == null ||
        !_isEntranceClear(scene.definition, transition.entryPoint)) {
      scene.mapImage?.dispose();
      _sceneFade.cancel();
      return;
    }

    // The zone belonged to the world being left; clear it so the Interact
    // button never lingers over the new region.
    final activeZone = _interactionTracker.activeZone;
    if (activeZone != null) {
      _eventBus.emit(InteractionUnavailable(triggerId: activeZone.id));
    }

    _removeWorldArt();
    for (final npc in _npcs) {
      npc.removeFromParent();
    }
    _npcs.clear();
    for (final pickup in _pickups) {
      pickup.removeFromParent();
    }
    _pickups.clear();
    for (final obstacle in _solidObstacles) {
      obstacle.removeFromParent();
    }
    _solidObstacles.clear();
    _cameraBoundsBehavior?.removeFromParent();
    _cameraBoundsBehavior = null;

    _worldMapImage?.dispose();
    _worldDefinition = scene.definition;
    _worldMapImage = scene.mapImage;
    _configureGeometry(_worldDefinition);
    _rebuildInteractionTracker();
    _mountWorldArt();
    _spawnNpcs();
    unawaited(_spawnEnemies());
    _spawnPickups();
    _spawnPuzzleStation();
    _attachCameraClamp();

    // The player and companion components are reused, so animations and input
    // wiring survive the switch; only their transform and collision geometry
    // change with the new world.
    final player = _player!;
    player.position.setValues(transition.entryPoint.x, transition.entryPoint.y);
    player.face(transition.facing);
    player.updateCollisionResolver(_collisionResolver);

    final turin = _turin;
    if (turin != null) {
      final target = CompanionFollow.targetBehind(
        player.position,
        player.currentFacing,
      );
      turin.position.setValues(target.x, target.y);
      turin.updateCollisionResolver(_collisionResolver);
    }

    final guardian = _guardian;
    if (guardian != null) {
      final leaderPosition = turin != null ? turin.position : player.position;
      final leaderFacing = turin != null
          ? turin.currentFacing
          : player.currentFacing;
      final target = CompanionFollow.targetBehind(leaderPosition, leaderFacing);
      guardian.position.setValues(target.x, target.y);
      guardian.updateCollisionResolver(_collisionResolver);
    }

    camera.follow(player, snap: true);
    _sceneFade.reveal();
    _emitRegion();
  }

  /// Reports the active region with its authored labels.
  ///
  /// Sent after a load and after every scene swap, so the HUD names the world
  /// the player is really in (a shop interior, or a region after a transition)
  /// instead of the one the session started in.
  void _emitRegion() {
    _eventBus.emit(
      RegionChanged(
        _worldDefinition.id,
        displayName: _worldDefinition.displayName,
        objectiveLabel: _worldDefinition.objectiveLabel,
      ),
    );
  }

  static CharacterFacing _facingFor(SceneEdge edge) => switch (edge) {
    SceneEdge.left => CharacterFacing.left,
    SceneEdge.right => CharacterFacing.right,
  };

  static CharacterFacing _facingForZone(WorldNpcFacing facing) =>
      switch (facing) {
        WorldNpcFacing.down => CharacterFacing.down,
        WorldNpcFacing.left => CharacterFacing.left,
        WorldNpcFacing.right => CharacterFacing.right,
        WorldNpcFacing.up => CharacterFacing.up,
      };

  /// Whether the destination's authored entrance fits inside the world and is
  /// clear of solids, using the same Float32 position the player will store.
  bool _isEntranceClear(WorldDefinition definition, WorldPoint entryPoint) {
    final spawn = Vector2(entryPoint.x, entryPoint.y);
    final bodyOffset = PlayerComponent.defaultCollisionBodyOffset;
    final bodySize = PlayerComponent.defaultCollisionBodySize;
    final body = Rect.fromCenter(
      center: Offset(spawn.x + bodyOffset.x, spawn.y + bodyOffset.y),
      width: bodySize.x,
      height: bodySize.y,
    );

    try {
      _spawnValidator.validateBody(
        definition: definition,
        left: body.left,
        top: body.top,
        right: body.right,
        bottom: body.bottom,
      );
      return true;
    } on ArgumentError {
      return false;
    }
  }

  /// Rebuilds the proximity tracker from the active world's zones.
  ///
  /// Called on construction and after every scene swap, so the destination
  /// region's interaction zones become live as soon as it is installed.
  void _rebuildInteractionTracker() {
    _interactionTracker = InteractionProximityTracker(
      zones: _worldDefinition.interactionZones.where(
        (zone) => !zone.isPickup || !_collectedPickupIds.contains(zone.id),
      ),
    );
  }

  /// Mounts glowing markers for uncollected pickup zones in the active world.
  void _spawnPickups() {
    for (final pickup in _pickups) {
      pickup.removeFromParent();
    }
    _pickups.clear();
    for (final zone in _worldDefinition.interactionZones) {
      if (!zone.isPickup || _collectedPickupIds.contains(zone.id)) {
        continue;
      }
      final pickup = ItemPickupComponent(
        pickupId: zone.id,
        position: Vector2(zone.bounds.center.x, zone.bounds.center.y),
      );
      _pickups.add(pickup);
      world.add(pickup);
    }
  }

  void _spawnPuzzleStation() {
    _puzzleStation?.removeFromParent();
    _puzzleStation = null;
    final zone = _worldDefinition.interactionZones
        .where((zone) => zone.id == 'navigation_station_console')
        .firstOrNull;
    final puzzleId = zone?.puzzleId;
    if (zone == null || puzzleId == null) {
      return;
    }
    final center = zone.bounds.center;
    final station = PuzzleStationComponent(
      puzzleId: puzzleId,
      position: Vector2(center.x, center.y),
      isRepaired: _navigationStationRepaired,
    );
    _puzzleStation = station;
    world.add(station);
  }

  void _markPuzzleSolved(String puzzleId) {
    if (puzzleId == navigationStationId) {
      _navigationStationRepaired = true;
      _puzzleStation?.markRepaired();
    }
  }

  /// Removes a collected pickup, rewires proximity and reports the reward.
  void _collectPickup(String pickupId) {
    if (!_collectedPickupIds.add(pickupId)) {
      return;
    }
    ItemPickupComponent? collected;
    for (final pickup in _pickups) {
      if (pickup.pickupId == pickupId) {
        collected = pickup;
        break;
      }
    }
    if (collected != null) {
      _pickups.remove(collected);
      collected.removeFromParent();
    }
    String? itemId;
    for (final zone in _worldDefinition.interactionZones) {
      if (zone.id == pickupId) {
        itemId = zone.itemId;
        break;
      }
    }
    _eventBus.emit(InteractionUnavailable(triggerId: pickupId));
    _rebuildInteractionTracker();
    if (itemId != null) {
      _eventBus.emit(ItemCollected(pickupId: pickupId, itemId: itemId));
    }
  }

  /// Spawns one component per authored NPC placement in the active world.
  ///
  /// The screen preloads every character a reachable region can place, so a
  /// missing resource means the wiring is wrong rather than that the world is
  /// empty; it throws instead of silently dropping the NPC.
  void _spawnNpcs() {
    for (final placement in _worldDefinition.npcPlacements) {
      // A recruited Guardian no longer appears as a stationary NPC.
      if (_guardianRecruited &&
          (placement.id == 'guardian' || placement.characterId == 'guardian')) {
        continue;
      }
      final resources = _npcResources[placement.characterId];
      if (resources == null) {
        throw StateError(
          'No animation resources for NPC "${placement.id}" '
          '(character "${placement.characterId}").',
        );
      }
      final npc = NpcComponent(
        resources: resources,
        position: Vector2(placement.position.x, placement.position.y),
        facing: placement.facing,
        displayHeight: placement.displayHeight,
      );
      _npcs.add(npc);
      world.add(npc);
    }
  }

  /// Mounts one component per unresolved authored enemy in the active world.
  ///
  /// Enemies mount after NPCs so their draw priority decides the stacking, and
  /// placements defeated earlier in the session stay absent after a swap.
  Future<void> _spawnEnemies() async {
    for (final enemy in _enemies) {
      enemy.removeFromParent();
    }
    _enemies.clear();
    _engagedPlacementId = null;
    _rearmOnExitPlacementId = null;
    for (final placement in _worldDefinition.enemyPlacements) {
      if (_defeatedPlacementIds.contains(placement.id)) {
        continue;
      }
      final enemy = OverworldEnemyComponent(placement: placement);
      _enemies.add(enemy);
      world.add(enemy);
    }
  }

  /// Reports contact with an overworld enemy exactly once per engagement.
  ///
  /// Contact is suppressed while a scene transition or a battle is already in
  /// flight, and a placement that ended an unresolved fight only triggers again
  /// after the player has stepped clear of it once.
  void _updateEnemyContact(PlayerComponent player) {
    if (_transitionActive) {
      return;
    }
    final body = player.collisionBody;

    final rearmId = _rearmOnExitPlacementId;
    if (rearmId != null && !_touches(body, rearmId)) {
      _rearmOnExitPlacementId = null;
    }
    if (_engagedPlacementId != null) {
      return;
    }

    for (final enemy in _enemies) {
      if (!body.overlaps(enemy.hitboxRect)) {
        continue;
      }
      if (_rearmOnExitPlacementId == enemy.placement.id) {
        continue;
      }
      _engagedPlacementId = enemy.placement.id;
      _rearmOnExitPlacementId = null;
      _eventBus.emit(
        EnemyEncounterTriggered(
          placementId: enemy.placement.id,
          enemyId: enemy.placement.enemyId,
        ),
      );
      return;
    }
  }

  bool _touches(Rect body, String placementId) {
    for (final enemy in _enemies) {
      if (enemy.placement.id == placementId &&
          body.overlaps(enemy.hitboxRect)) {
        return true;
      }
    }
    return false;
  }

  /// Applies the outcome of a battle to the overworld enemy that started it.
  void _resolveOverworldEnemy(ResolveOverworldEnemy command) {
    if (command.defeated) {
      _defeatedPlacementIds.add(command.placementId);
      for (final enemy in _enemies) {
        if (enemy.placement.id == command.placementId) {
          enemy.removeFromParent();
        }
      }
      _enemies.removeWhere(
        (enemy) => enemy.placement.id == command.placementId,
      );
      _engagedPlacementId = null;
      _rearmOnExitPlacementId = null;
      return;
    }

    if (_engagedPlacementId == command.placementId) {
      _engagedPlacementId = null;
    }
    _rearmOnExitPlacementId = command.placementId;
  }

  void _configureGeometry(WorldDefinition definition) {
    _worldBounds = toGameWorldBounds(definition);
    _solidObstacleBounds = toSolidObstacleRects(definition);
    _collisionResolver = PlayerCollisionResolver(
      worldBounds: _worldBounds,
      obstacles: _solidObstacleBounds,
    );
  }

  /// Mounts the background, map art and solid placeholders for the active
  /// world.
  void _mountWorldArt() {
    if (_worldMapImage != null) {
      final bounds = _worldDefinition.bounds;
      _mapSprite = SpriteComponent(
        sprite: Sprite(_worldMapImage!),
        size: Vector2(bounds.width, bounds.height),
        position: Vector2(bounds.left, bounds.top),
        anchor: Anchor.topLeft,
        priority: -1000,
      );
      _worldArt.add(_mapSprite!);
      world.add(_mapSprite!);
    } else {
      final background = TemporaryBackground();
      _worldArt.add(background);
      add(background);
      final groundGrid = TemporaryGroundGrid();
      _worldArt.add(groundGrid);
      world.add(groundGrid);
    }

    final mapPresent = _worldMapImage != null;
    for (final bounds in _solidObstacleBounds) {
      final obstacle = SolidObstacle(bounds: bounds, debugVisible: !mapPresent);
      _solidObstacles.add(obstacle);
      world.add(obstacle);
    }
  }

  void _removeWorldArt() {
    for (final component in _worldArt) {
      component.removeFromParent();
    }
    _worldArt.clear();
    _mapSprite = null;
  }

  void _attachCameraClamp() {
    final behavior = CameraBoundsBehavior(
      clamp: CameraClamp(worldBounds: _worldBounds),
    );
    _cameraBoundsBehavior = behavior;
    camera.viewfinder.add(behavior);
  }

  PlayerComponent _createPlayer(VirtualJoystick joystick, WorldPoint spawn) {
    return PlayerComponent(
      movement: _playerMovement,
      readInput: () => (_movementEnabled && !_movementLocked)
          ? joystick.relativeDelta
          : Vector2.zero(),
      collisionResolver: _collisionResolver,
      position: Vector2(spawn.x, spawn.y),
      characterResources: _protagonistResources,
    );
  }

  bool _canSpawn(PlayerComponent player) {
    try {
      _validateSpawn(player);
      return true;
    } on ArgumentError {
      return false;
    }
  }

  void _validateSpawn(PlayerComponent player) {
    final body = player.collisionBody;
    _spawnValidator.validateBody(
      definition: _worldDefinition,
      left: body.left,
      top: body.top,
      right: body.right,
      bottom: body.bottom,
    );
  }

  void _onCommand(GameCommand command) {
    if (command is SetPlayerMovementEnabled) {
      _movementEnabled = command.enabled;
      final player = _player;
      if (!command.enabled && player != null) {
        // A pause is exactly when a save snapshot is taken, so report the
        // resting position immediately rather than on the next throttle tick.
        _emitPosition(player.position);
      }
      return;
    }
    if (command is ActivateInteractionZone) {
      _activateInteractionZone(command.triggerId);
      return;
    }
    if (command is CollectItemPickup) {
      _collectPickup(command.pickupId);
      return;
    }
    if (command is MarkPuzzleSolved) {
      _markPuzzleSolved(command.puzzleId);
      return;
    }
    if (command is ResolveOverworldEnemy) {
      _resolveOverworldEnemy(command);
      return;
    }
    if (command is RecruitGuardian) {
      recruitGuardian();
    }
  }

  /// Starts the scene transition of the authored zone, if it has one.
  ///
  /// The zone is looked up in the active world, so a command that arrives after
  /// a swap can only act on the world the player is really in. Dialogue zones
  /// have no destination and are ignored: the application opens their content.
  void _activateInteractionZone(String triggerId) {
    if (_transitionActive) {
      return;
    }
    WorldInteractionZone? zone;
    for (final candidate in _worldDefinition.interactionZones) {
      if (candidate.id == triggerId) {
        zone = candidate;
        break;
      }
    }
    final regionId = zone?.targetRegionId;
    final entryPoint = zone?.targetEntryPoint;
    if (zone == null || regionId == null || entryPoint == null) {
      return;
    }
    _beginSceneTransition(
      SceneTransition(
        targetWorldId: regionId,
        entryPoint: entryPoint,
        facing: _facingForZone(zone.facing),
      ),
    );
  }

  void _reportPosition(PlayerComponent player, double dt) {
    _positionReportElapsed += dt;
    final position = player.position;
    final last = _lastReportedPosition;
    final moved =
        last == null ||
        (position.x - last.x).abs() >= _positionReportDistance ||
        (position.y - last.y).abs() >= _positionReportDistance;
    if (!moved) {
      return;
    }
    if (last != null && _positionReportElapsed < _positionReportInterval) {
      return;
    }
    _emitPosition(position);
  }

  void _emitPosition(Vector2 position) {
    _lastReportedPosition = Vector2.copy(position);
    _positionReportElapsed = 0;
    _eventBus.emit(PlayerPositionChanged(x: position.x, y: position.y));
  }

  /// Spawns the Guardian companion, following Turin, when recruited.
  Future<void> _spawnGuardian(PlayerComponent player) async {
    final resources = _guardianResources;
    final turin = _turin;
    if (resources == null || turin == null) {
      return;
    }
    Vector2 leaderPosition() => turin.position;
    CharacterFacing leaderFacing() => turin.currentFacing;
    final initial = CompanionFollow.targetBehind(
      turin.position,
      turin.currentFacing,
    );
    final guardian = GuardianComponent(
      resources: resources,
      readProtagonistPosition: leaderPosition,
      readProtagonistFacing: leaderFacing,
      collisionResolver: _collisionResolver,
      initialPosition: initial,
    );
    await world.add(guardian);
    _guardian = guardian;
  }

  /// Releases protagonist resources owned by this game.
  ///
  /// Safe to call multiple times; used by [onRemove] and by the screen when a
  /// constructed game is discarded before it is mounted.
  void disposeProtagonistResources() {
    _protagonistResources?.dispose();
    _protagonistResources = null;
  }

  /// Releases Turin resources owned by this game. Idempotent.
  void disposeTurinResources() {
    _turinResources?.dispose();
    _turinResources = null;
  }

  /// Releases Guardian resources owned by this game. Idempotent.
  void disposeGuardianResources() {
    _guardianResources?.dispose();
    _guardianResources = null;
  }

  /// Releases every NPC resource owned by this game. Idempotent.
  void disposeNpcResources() {
    for (final resources in _npcResources.values) {
      resources.dispose();
    }
    _npcResources.clear();
  }

  /// Releases the owned world map image, if any. Idempotent.
  void disposeWorldMapImage() {
    _worldMapImage?.dispose();
    _worldMapImage = null;
    _mapSprite = null;
  }

  @override
  void onRemove() {
    super.onRemove();
    _pendingScene?.mapImage?.dispose();
    _pendingScene = null;
    _commandSubscription?.cancel();
    _commandSubscription = null;
    disposeProtagonistResources();
    disposeTurinResources();
    disposeGuardianResources();
    disposeNpcResources();
    disposeWorldMapImage();
  }
}
