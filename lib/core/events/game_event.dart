/// Events published by the game engine towards the Flutter application layer.
///
/// Keep this hierarchy small and intentional: each event is part of the
/// application/game contract and must not expose internal Flame components.
sealed class GameEvent {
  const GameEvent();
}

/// The Flame world finished loading and is ready to be presented.
final class GameReady extends GameEvent {
  const GameReady();
}

/// The Flame world could not finish loading.
final class GameLoadFailed extends GameEvent {
  const GameLoadFailed({required this.message});

  /// Non-sensitive diagnostic text suitable for logs and tests.
  final String message;
}
