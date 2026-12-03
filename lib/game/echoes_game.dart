import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';
import 'world/temporary_background.dart';

/// Root Flame game for Echoes of Logic.
///
/// This is still a world shell: no player, input, map or collision exists yet.
/// Gameplay systems will be attached under `lib/game/` in later phases. The
/// class depends only on a [GameEventBus] contract, never on Flutter widgets,
/// repositories or databases.
class EchoesGame extends FlameGame {
  EchoesGame({required GameEventBus eventBus}) : _eventBus = eventBus;

  final GameEventBus _eventBus;
  bool _readyEmitted = false;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    try {
      await super.onLoad();
      await add(TemporaryBackground());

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
