import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import 'components/player_component.dart';
import 'input/virtual_joystick.dart';
import 'movement/player_movement.dart';
import 'world/temporary_background.dart';
import 'world/temporary_ground_grid.dart';

/// Root Flame game for Echoes of Logic.
///
/// This phase adds a placeholder player, a touch joystick and a following
/// camera. There is still no map, collision or combat. The class depends only
/// on a [GameEventBus] contract, never on Flutter widgets, repositories or
/// databases.
class EchoesGame extends FlameGame {
  EchoesGame({
    required GameEventBus eventBus,
    PlayerMovement playerMovement = const PlayerMovement(),
  }) : _eventBus = eventBus,
       _playerMovement = playerMovement;

  static const double _cameraZoom = 2;

  final GameEventBus _eventBus;
  final PlayerMovement _playerMovement;
  bool _readyEmitted = false;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    try {
      await super.onLoad();

      await add(TemporaryBackground());
      await world.add(TemporaryGroundGrid());

      final joystick = VirtualJoystick();
      await camera.viewport.add(joystick);

      final player = PlayerComponent(
        movement: _playerMovement,
        readInput: () => joystick.relativeDelta,
      );
      await world.add(player);

      camera.viewfinder.zoom = _cameraZoom;
      camera.follow(player, snap: true);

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
