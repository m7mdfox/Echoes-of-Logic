import 'game_command.dart';
import 'game_command_bus.dart';

/// Coordinates player-movement pauses requested by independent overlays.
///
/// Each caller passes its own owner token, so one overlay closing can never
/// resume movement that another overlay still holds. The bus receives a
/// command only when the set of paused owners changes between empty and
/// non-empty, which keeps [SetPlayerMovementEnabled] traffic at two commands
/// per pause cycle regardless of how many owners overlap.
final class MovementGate {
  MovementGate(this._bus);

  final GameCommandBus _bus;
  final Set<Object> _pausedBy = <Object>{};

  /// Whether at least one owner currently holds a pause.
  bool get isPaused => _pausedBy.isNotEmpty;

  /// Pauses movement for [owner].
  ///
  /// A repeated pause from the same owner is ignored, and the command is sent
  /// only on the transition from zero to one paused owner.
  void pause(Object owner) {
    if (_pausedBy.add(owner) && _pausedBy.length == 1) {
      _bus.send(const SetPlayerMovementEnabled(enabled: false));
    }
  }

  /// Releases the pause held by [owner].
  ///
  /// Resuming an owner that is not paused is ignored, and the command is sent
  /// only on the transition from one to zero paused owners.
  void resume(Object owner) {
    if (_pausedBy.remove(owner) && _pausedBy.isEmpty) {
      _bus.send(const SetPlayerMovementEnabled(enabled: true));
    }
  }
}
