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

/// The player entered an interaction zone.
///
/// The payload is plain data: the UI uses [dialogueId] to load content and
/// [promptLabel] to label the Interact action. A scene zone instead carries
/// [targetRegionId]; the UI then asks the engine to perform the transition with
/// `ActivateInteractionZone` rather than opening a dialogue. No Flame component
/// is exposed.
final class InteractionAvailable extends GameEvent {
  const InteractionAvailable({
    required this.triggerId,
    required this.promptLabel,
    this.dialogueId,
    this.targetRegionId,
    this.itemId,
    this.puzzleId,
  });

  final String triggerId;

  /// Dialogue opened by the zone, or `null` for a scene zone.
  final String? dialogueId;

  /// Region the zone transitions to, or `null` for other zone kinds.
  final String? targetRegionId;

  /// Item collected by a pickup zone, or `null` for other zone kinds.
  final String? itemId;

  /// Puzzle opened by a puzzle zone, or `null` for other zone kinds.
  final String? puzzleId;

  final String promptLabel;

  /// Whether activating the zone changes the active world.
  bool get isSceneTransition => targetRegionId != null;

  /// Whether activating the zone collects an item.
  bool get isItemPickup => itemId != null;

  /// Whether activating the zone opens a puzzle.
  bool get isPuzzle => puzzleId != null;
}

/// The player left the interaction zone identified by [triggerId].
final class InteractionUnavailable extends GameEvent {
  const InteractionUnavailable({required this.triggerId});

  final String triggerId;
}

/// The player's current world position.
///
/// Reported once after the world loads, then at most every 0.25 seconds while
/// the player moves at least one world unit, and immediately when movement is
/// paused so a save captures the exact resting position. Carries plain doubles:
/// no Flame component or vector is exposed to the application layer.
final class PlayerPositionChanged extends GameEvent {
  const PlayerPositionChanged({required this.x, required this.y});

  /// Player component position in world space (the sprite's visual centre).
  final double x;
  final double y;
}

/// The active world changed, either on load or through a region transition.
///
/// Carries the region identity so the application can save and restore the
/// region the player is really in, plus the destination's authored labels so
/// the HUD names the region the player is standing in rather than the one the
/// session started in. Labels are `null` when the world authors none, and are
/// optional so callers that only care about identity stay unchanged.
final class RegionChanged extends GameEvent {
  const RegionChanged(this.regionId, {this.displayName, this.objectiveLabel});

  /// World definition id of the active region.
  final String regionId;

  /// Authored player-facing region name of the active world, if any.
  final String? displayName;

  /// Authored objective line of the active world, if any.
  final String? objectiveLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RegionChanged &&
          other.regionId == regionId &&
          other.displayName == displayName &&
          other.objectiveLabel == objectiveLabel;

  @override
  int get hashCode => Object.hash(regionId, displayName, objectiveLabel);

  @override
  String toString() => 'RegionChanged($regionId, $displayName)';
}

/// The player's collision body touched an authored overworld enemy.
///
/// The engine reports contact once and then waits for a resolve command, so the
/// application can open a battle without the trigger firing every frame. Only
/// plain identifiers cross the boundary; the encounter content is resolved by
/// the application through the combat registry.
final class ItemCollected extends GameEvent {
  const ItemCollected({required this.pickupId, required this.itemId});

  final String pickupId;
  final String itemId;
}

final class EnemyEncounterTriggered extends GameEvent {
  const EnemyEncounterTriggered({
    required this.placementId,
    required this.enemyId,
  });

  /// Identity of the placement in the active world definition.
  final String placementId;

  /// Registry key of the encounter the placement starts.
  final String enemyId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EnemyEncounterTriggered &&
          other.placementId == placementId &&
          other.enemyId == enemyId;

  @override
  int get hashCode => Object.hash(placementId, enemyId);

  @override
  String toString() => 'EnemyEncounterTriggered($placementId, $enemyId)';
}

/// A dodge-box run finished.
///
/// Carries only plain data so the application can apply the result without
/// reaching into the Flame arena.
final class DodgeCompleted extends GameEvent {
  const DodgeCompleted({
    required this.hitsTaken,
    required this.durationSeconds,
  });

  /// Number of projectile collisions during the run.
  final int hitsTaken;

  /// Elapsed arena duration in seconds.
  final double durationSeconds;
}
