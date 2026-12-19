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

/// Removes the collected pickup zone from the active world.
final class CollectItemPickup extends GameCommand {
  const CollectItemPickup({required this.pickupId});

  final String pickupId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CollectItemPickup && other.pickupId == pickupId;

  @override
  int get hashCode => pickupId.hashCode;

  @override
  String toString() => 'CollectItemPickup($pickupId)';
}

/// Updates the overworld marker for a solved puzzle.
final class MarkPuzzleSolved extends GameCommand {
  const MarkPuzzleSolved(this.puzzleId);

  final String puzzleId;
}

/// Resolves the overworld enemy identified by [placementId] after a battle.
///
/// A [defeated] enemy stays gone for the active session, so it is removed from
/// the world. An undefeated one stays in place but is re-armed: it only starts a
/// battle again once the player has stepped clear of its footprint and returned,
/// which keeps a lost or abandoned fight from retriggering in a loop.
/// Recruits the Guardian (Rithm) into the party, if not already recruited.
final class RecruitGuardian extends GameCommand {
  const RecruitGuardian();

  @override
  bool operator ==(Object other) => other is RecruitGuardian;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'RecruitGuardian()';
}

final class ResolveOverworldEnemy extends GameCommand {
  const ResolveOverworldEnemy({
    required this.placementId,
    required this.defeated,
  });

  /// Identity of the placement in the active world definition.
  final String placementId;

  /// Whether the enemy was removed (victory or spared) rather than escaped.
  final bool defeated;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResolveOverworldEnemy &&
          other.placementId == placementId &&
          other.defeated == defeated;

  @override
  int get hashCode => Object.hash(placementId, defeated);

  @override
  String toString() =>
      'ResolveOverworldEnemy($placementId, defeated: $defeated)';
}
