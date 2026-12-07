import '../../features/characters/domain/character_facing.dart';
import '../../features/exploration/domain/world_point.dart';

/// A pending switch from the active world to another one.
///
/// Both transition sources produce this value: an authored edge link (the
/// player walked off a horizontal boundary) and an activated scene interaction
/// zone (the player confirmed a shop door or an exit mat). The engine owns when
/// and how the switch is performed; the value only carries the destination, the
/// arrival position and the arrival facing.
final class SceneTransition {
  const SceneTransition({
    required this.targetWorldId,
    required this.entryPoint,
    required this.facing,
  });

  /// World definition id the player travels to.
  final String targetWorldId;

  /// Player component position in [targetWorldId] on arrival.
  final WorldPoint entryPoint;

  /// Direction the player faces after arriving.
  final CharacterFacing facing;
}
