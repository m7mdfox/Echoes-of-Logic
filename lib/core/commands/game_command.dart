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

/// Activates the interaction zone identified by [triggerId] in the engine.
///
/// The engine resolves the zone in the active world and starts its scene
/// transition when the zone has a destination. Zones without one are owned by
/// the application layer (the dialogue overlay) and are ignored here, so a
/// stale command can never open or move anything by itself.
final class ActivateInteractionZone extends GameCommand {
  const ActivateInteractionZone({required this.triggerId});

  /// Identity of the zone in the active world definition.
  final String triggerId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivateInteractionZone && other.triggerId == triggerId;

  @override
  int get hashCode => triggerId.hashCode;

  @override
  String toString() => 'ActivateInteractionZone($triggerId)';
}
