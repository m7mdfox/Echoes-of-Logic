import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/commands/game_command.dart';
import '../core/commands/game_command_bus.dart';
import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import '../features/exploration/domain/development_world_definition.dart';
import '../features/exploration/domain/player_spawn_validator.dart';
import '../features/exploration/domain/world_definition.dart';
import '../features/exploration/domain/world_point.dart';
import 'camera/camera_bounds_behavior.dart';
import 'characters/character_animation_resources.dart';
import 'collision/player_collision_resolver.dart';
import 'components/npc_component.dart';
import 'components/player_component.dart';
import 'components/turin_component.dart';
import 'input/virtual_joystick.dart';
import 'interaction/interaction_proximity_tracker.dart';
import 'movement/companion_follow.dart';
import 'movement/player_movement.dart';
import 'world/solid_obstacle.dart';
import 'world/temporary_background.dart';
import 'world/temporary_ground_grid.dart';
import 'world/world_bounds.dart';
import 'world/world_geometry.dart';

/// Root Flame game for Echoes of Logic.
///
/// The playable world is described by a single [WorldDefinition]; bounds,
/// solid obstacles, camera configuration and the player spawn are all derived
/// from it. There is still no real map, combat or persistence. The class
/// depends only on a [GameEventBus] contract, never on Flutter widgets,
/// repositories or databases.
class EchoesGame extends FlameGame {
  EchoesGame({
    required GameEventBus eventBus,
    GameCommandBus? commandBus,
    PlayerMovement playerMovement = const PlayerMovement(),
    WorldDefinition? worldDefinition,
    CharacterAnimationResources? protagonistResources,
    CharacterAnimationResources? turinResources,
    Map<String, CharacterAnimationResources> npcResources = const {},
    ui.Image? worldMapImage,
    WorldPoint? initialPlayerPosition,
  }) : _eventBus = eventBus,
       _commandBus = commandBus,
       _playerMovement = playerMovement,
       _worldDefinition = worldDefinition ?? createDevelopmentWorldDefinition(),
       _protagonistResources = protagonistResources,
       _turinResources = turinResources,
       _npcResources = Map<String, CharacterAnimationResources>.of(
         npcResources,
       ),
       _worldMapImage = worldMapImage,
       _initialPlayerPosition = initialPlayerPosition {
    _worldBounds = toGameWorldBounds(_worldDefinition);
    _solidObstacleBounds = toSolidObstacleRects(_worldDefinition);
    _collisionResolver = PlayerCollisionResolver(
      worldBounds: _worldBounds,
      obstacles: _solidObstacleBounds,
    );
    _interactionTracker = InteractionProximityTracker(
      zones: _worldDefinition.interactionZones,
    );
  }

  static const double _cameraZoom = 2;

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
  final WorldDefinition _worldDefinition;
  late final WorldBounds _worldBounds;
  late final List<Rect> _solidObstacleBounds;
  late final PlayerCollisionResolver _collisionResolver;
  late final InteractionProximityTracker _interactionTracker;
  PlayerComponent? _player;
  StreamSubscription<GameCommand>? _commandSubscription;
  bool _movementEnabled = true;
  bool _readyEmitted = false;
  CharacterAnimationResources? _protagonistResources;
  CharacterAnimationResources? _turinResources;
  final Map<String, CharacterAnimationResources> _npcResources;
  ui.Image? _worldMapImage;
  SpriteComponent? _mapSprite;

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

      if (_worldMapImage != null) {
        final sprite = Sprite(_worldMapImage!);
        _mapSprite = SpriteComponent(
          sprite: sprite,
          size: Vector2(1600, 1200),
          position: Vector2(-800, -600),
          anchor: Anchor.topLeft,
          priority: -1000,
        );
        await world.add(_mapSprite!);
      } else {
        await add(TemporaryBackground());
        await world.add(TemporaryGroundGrid());
      }

      final mapPresent = _worldMapImage != null;
      for (final bounds in _solidObstacleBounds) {
        await world.add(
          SolidObstacle(bounds: bounds, debugVisible: !mapPresent),
        );
      }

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
      }

      for (final placement in _worldDefinition.npcPlacements) {
        final resources = _npcResources[placement.characterId];
        if (resources == null) {
          throw StateError(
            'No animation resources for NPC "${placement.id}" '
            '(character "${placement.characterId}").',
          );
        }
        await world.add(
          NpcComponent(
            resources: resources,
            position: Vector2(placement.position.x, placement.position.y),
            facing: placement.facing,
            displayHeight: placement.displayHeight,
          ),
        );
      }

      camera.viewfinder.zoom = _cameraZoom;
      camera.follow(player, snap: true);
      camera.viewfinder.add(
        CameraBoundsBehavior(clamp: CameraClamp(worldBounds: _worldBounds)),
      );

      _commandSubscription = _commandBus?.commands.listen(_onCommand);
      _emitPosition(player.position);

      if (!_readyEmitted) {
        _readyEmitted = true;
        _eventBus.emit(const GameReady());
      }
    } catch (error, stackTrace) {
      disposeProtagonistResources();
      disposeTurinResources();
      disposeNpcResources();
      _eventBus.emit(
        const GameLoadFailed(
          message: 'The game engine could not be initialized.',
        ),
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  PlayerComponent _createPlayer(VirtualJoystick joystick, WorldPoint spawn) {
    return PlayerComponent(
      movement: _playerMovement,
      readInput: () =>
          _movementEnabled ? joystick.relativeDelta : Vector2.zero(),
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
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final player = _player;
    if (player == null) {
      return;
    }

    _reportPosition(player, dt);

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
          promptLabel: current.promptLabel,
        ),
      );
    } else if (previous != null) {
      _eventBus.emit(InteractionUnavailable(triggerId: previous.id));
    }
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
    _commandSubscription?.cancel();
    _commandSubscription = null;
    disposeProtagonistResources();
    disposeTurinResources();
    disposeNpcResources();
    disposeWorldMapImage();
  }
}
