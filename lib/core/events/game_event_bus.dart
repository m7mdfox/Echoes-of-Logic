import 'dart:async';

import 'game_event.dart';

/// One-way, controlled communication channel from the game engine to the app.
///
/// The bus is injected into the Flame game. UI widgets listen to [events] but
/// never read game components directly. Future UI-to-engine commands should be
/// added as a separate, equally explicit channel rather than by exposing
/// component internals.
class GameEventBus {
  final StreamController<GameEvent> _controller =
      StreamController<GameEvent>.broadcast();
  bool _isDisposed = false;

  /// Broadcast stream; subscribers only receive events emitted after they
  /// subscribe.
  Stream<GameEvent> get events => _controller.stream;

  void emit(GameEvent event) {
    if (_isDisposed) {
      return;
    }
    _controller.add(event);
  }

  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await _controller.close();
  }
}
