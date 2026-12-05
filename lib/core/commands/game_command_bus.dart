import 'dart:async';

import 'game_command.dart';

/// One-way, controlled communication channel from the application to the game.
///
/// UI code sends commands here; the engine subscribes. Widgets never reach into
/// Flame components directly. Like `GameEventBus`, this is a broadcast stream,
/// so the engine only receives commands sent after it subscribes.
class GameCommandBus {
  final StreamController<GameCommand> _controller =
      StreamController<GameCommand>.broadcast();
  bool _isDisposed = false;

  /// Broadcast stream; subscribers only receive commands sent after they
  /// subscribe.
  Stream<GameCommand> get commands => _controller.stream;

  void send(GameCommand command) {
    if (_isDisposed) {
      return;
    }
    _controller.add(command);
  }

  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await _controller.close();
  }
}
