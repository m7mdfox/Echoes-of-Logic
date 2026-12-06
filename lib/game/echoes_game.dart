import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import '../features/characters/domain/character_facing.dart';
import '../features/exploration/domain/development_world_definition.dart';
import '../features/exploration/domain/player_spawn_validator.dart';
import '../features/exploration/domain/scene_edge_link.dart';
import '../features/exploration/domain/world_definition.dart';
import '../features/exploration/domain/world_point.dart';
import 'camera/camera_bounds_behavior.dart';
import 'characters/character_animation_resources.dart';
import 'collision/player_collision_resolver.dart';
import 'components/player_component.dart';
import 'components/turin_component.dart';
import 'input/virtual_joystick.dart';
import 'movement/companion_follow.dart';
import 'movement/player_movement.dart';
import 'scene/scene_fade.dart';
import 'scene/scene_fade_overlay.dart';
import 'scene/scene_loader.dart';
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
    PlayerMovement playerMovement = const PlayerMovement(),
    WorldDefinition? worldDefinition,
    CharacterAnimationResources? protagonistResources,
    CharacterAnimationResources? turinResources,
    ui.Image? worldMapImage,
    SceneLoader? sceneLoader,
    List<SceneEdgeLink> sceneLinks = const <SceneEdgeLink>[],
  }) : _eventBus = eventBus,
       _playerMovement = playerMovement,
       _worldDefinition = worldDefinition ?? createDevelopmentWorldDefinition(),
       _protagonistResources = protagonistResources,
       _turinResources = turinResources,
       _worldMapImage = worldMapImage,
       _sceneLoader = sceneLoader,
       _sceneLinks = List<SceneEdgeLink>.unmodifiable(sceneLinks) {
    _configureGeometry(_worldDefinition);
  }

  static const double _cameraZoom = 2;

  /// Distance from a world boundary (in world units) that counts as reaching
  /// it. The collision resolver keeps the player's feet body flush against the
  /// boundary, so this only absorbs Float32 rounding.
  static const double _edgeContactTolerance = 0.5;

  /// Distance the player must move back from both boundaries before an exit can
  /// trigger again, so a failed scene load cannot retrigger every frame.
  static const double _edgeRearmDistance = 8;

  /// Validates the player's concrete collision body before the world is built.
  static const PlayerSpawnValidator _spawnValidator = PlayerSpawnValidator();

  final GameEventBus _eventBus;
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
  bool _readyEmitted = false;
  CharacterAnimationResources? _protagonistResources;
  CharacterAnimationResources? _turinResources;
  ui.Image? _worldMapImage;
  SpriteComponent? _mapSprite;
  PlayerComponent? _player;
  TurinComponent? _turin;
  CameraBoundsBehavior? _cameraBoundsBehavior;
  LoadedScene? _pendingScene;
  SceneEdgeLink? _activeLink;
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
      final player = PlayerComponent(
        movement: _playerMovement,
        // Movement is suspended for the whole scene transition, including the
        // black hold and the fade back in.
        readInput: () =>
            _movementLocked ? Vector2.zero() : joystick.relativeDelta,
        collisionResolver: _collisionResolver,
        position: Vector2(
          _worldDefinition.spawnPoint.x,
          _worldDefinition.spawnPoint.y,
        ),
        characterResources: _protagonistResources,
      );
      final body = player.collisionBody;
      _spawnValidator.validateBody(
        definition: _worldDefinition,
        left: body.left,
        top: body.top,
        right: body.right,
        bottom: body.bottom,
      );

      _mountWorldArt();

      await camera.viewport.add(joystick);
      await world.add(player);
      _player = player;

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

      camera.viewfinder.zoom = _cameraZoom;
      camera.follow(player, snap: true);
      _attachCameraClamp();
      await camera.viewport.add(_fadeOverlay);

      if (!_readyEmitted) {
        _readyEmitted = true;
        _eventBus.emit(const GameReady());
      }
    } catch (error, stackTrace) {
      disposeProtagonistResources();
      disposeTurinResources();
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
      _beginSceneTransition(link);
      return;
    }
  }

  bool _hasReachedEdge(SceneEdge edge, Rect body) => switch (edge) {
    SceneEdge.left => body.left <= _worldBounds.left + _edgeContactTolerance,
    SceneEdge.right => body.right >= _worldBounds.right - _edgeContactTolerance,
  };

  void _beginSceneTransition(SceneEdgeLink link) {
    _transitionActive = true;
    _exitArmed = false;
    _movementLocked = true;
    _activeLink = link;
    _sceneFade.start();
    _loadDestinationScene(_sceneLoader!, link.toWorldId);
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
      _activeLink = null;
      _sceneFade.cancel();
    }
  }

  /// Swaps the active world while the viewport is fully black.
  void _applyPendingScene() {
    final scene = _pendingScene!;
    final link = _activeLink;
    _pendingScene = null;
    _activeLink = null;

    if (link == null || !_isEntranceClear(scene.definition, link.entryPoint)) {
      scene.mapImage?.dispose();
      _sceneFade.cancel();
      return;
    }

    _removeWorldArt();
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
    _mountWorldArt();
    _attachCameraClamp();

    // The player and companion components are reused, so animations and input
    // wiring survive the switch; only their transform and collision geometry
    // change with the new world.
    final player = _player!;
    player.position.setValues(link.entryPoint.x, link.entryPoint.y);
    player.face(_facingFor(link.edge));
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

    camera.follow(player, snap: true);
    _sceneFade.reveal();
  }

  static CharacterFacing _facingFor(SceneEdge edge) => switch (edge) {
    SceneEdge.left => CharacterFacing.left,
    SceneEdge.right => CharacterFacing.right,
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
      _mapSprite = SpriteComponent(
        sprite: Sprite(_worldMapImage!),
        size: Vector2(1600, 1200),
        position: Vector2(-800, -600),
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
    disposeProtagonistResources();
    disposeTurinResources();
    disposeWorldMapImage();
  }
}
