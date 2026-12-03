import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import 'camera/camera_bounds_behavior.dart';
import 'collision/player_collision_resolver.dart';
import 'components/player_component.dart';
import 'input/virtual_joystick.dart';
import 'movement/player_movement.dart';
import 'world/solid_obstacle.dart';
import 'world/temporary_background.dart';
import 'world/temporary_ground_grid.dart';
import 'world/world_bounds.dart';

/// Root Flame game for Echoes of Logic.
///
/// This phase adds a temporary bounded world, solid-obstacle collision and a
/// zoom-aware camera clamp on top of the placeholder player and joystick. There
/// is still no real map, combat or persistence. The class depends only on a
/// [GameEventBus] contract, never on Flutter widgets, repositories or
/// databases.
class EchoesGame extends FlameGame {
  EchoesGame({
    required GameEventBus eventBus,
    PlayerMovement playerMovement = const PlayerMovement(),
    WorldBounds? worldBounds,
    List<Rect>? solidObstacleBounds,
  }) : _eventBus = eventBus,
       _playerMovement = playerMovement,
       _worldBounds = worldBounds ?? createDevelopmentWorldBounds(),
       _solidObstacleBounds = List<Rect>.unmodifiable(
         solidObstacleBounds ?? developmentSolidObstacleBounds,
       ) {
    _collisionResolver = PlayerCollisionResolver(
      worldBounds: _worldBounds,
      obstacles: _solidObstacleBounds,
    );
  }

  static const double _cameraZoom = 2;

  final GameEventBus _eventBus;
  final PlayerMovement _playerMovement;
  final WorldBounds _worldBounds;
  final List<Rect> _solidObstacleBounds;
  late final PlayerCollisionResolver _collisionResolver;
  bool _readyEmitted = false;

  /// Authoritative playable world bounds for this game session.
  WorldBounds get worldBounds => _worldBounds;

  /// Solid obstacle rectangles used by collision and rendering.
  List<Rect> get solidObstacleBounds => _solidObstacleBounds;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    try {
      await super.onLoad();

      await add(TemporaryBackground());
      await world.add(TemporaryGroundGrid());

      for (final bounds in _solidObstacleBounds) {
        await world.add(SolidObstacle(bounds: bounds));
      }

      final joystick = VirtualJoystick();
      await camera.viewport.add(joystick);

      final player = PlayerComponent(
        movement: _playerMovement,
        readInput: () => joystick.relativeDelta,
        collisionResolver: _collisionResolver,
      );
      await world.add(player);

      camera.viewfinder.zoom = _cameraZoom;
      camera.follow(player, snap: true);
      camera.viewfinder.add(
        CameraBoundsBehavior(clamp: CameraClamp(worldBounds: _worldBounds)),
      );

      if (!_readyEmitted) {
        _readyEmitted = true;
        _eventBus.emit(const GameReady());
      }
    } catch (error, stackTrace) {
      _eventBus.emit(
        const GameLoadFailed(
          message: 'The game engine could not be initialized.',
        ),
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
