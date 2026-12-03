import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../core/events/game_event.dart';
import '../core/events/game_event_bus.dart';

/// Root Flame game for Echoes of Logic.
///
/// This is intentionally an empty world shell. Gameplay systems (world,
/// camera, input, collision, effects) will be attached under `lib/game/` in
/// later phases. The class depends only on a [GameEventBus] contract, never on
/// Flutter widgets, repositories or databases.
class EchoesGame extends FlameGame {
  EchoesGame({required GameEventBus eventBus}) : _eventBus = eventBus;

  final GameEventBus _eventBus;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _eventBus.emit(const GameReady());
  }
}
