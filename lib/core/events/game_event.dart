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
/// [promptLabel] to label the Interact action. No Flame component is exposed.
final class InteractionAvailable extends GameEvent {
  const InteractionAvailable({
    required this.triggerId,
    required this.dialogueId,
    required this.promptLabel,
  });

  final String triggerId;
  final String dialogueId;
  final String promptLabel;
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
