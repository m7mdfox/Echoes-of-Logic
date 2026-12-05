/// Commands sent from the Flutter application layer to the game engine.
///
/// Commands are requests to perform an action; they are deliberately separate
/// from `GameEvent` notifications. They carry plain data and must never expose
/// Flame components or other engine internals.
sealed class GameCommand {
  const GameCommand();
}

/// Enables or disables player movement input.
///
/// Movement is gated inside the engine so a Flutter overlay never reaches into
/// a Flame component. Other simulation systems continue to run.
final class SetPlayerMovementEnabled extends GameCommand {
  const SetPlayerMovementEnabled({required this.enabled});

  final bool enabled;
}
