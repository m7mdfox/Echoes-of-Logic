import 'world_point.dart';

/// Horizontal world boundary a scene exit can be placed on.
enum SceneEdge { left, right }

/// Authored link from one absolute horizontal boundary of a world to another
/// world.
///
/// The player leaves [fromWorldId] when its collision body reaches [edge] and
/// enters [toWorldId] at [entryPoint], facing the same direction as the exit.
/// The link is only data: the engine owns when and how the transition is
/// performed.
final class SceneEdgeLink {
  const SceneEdgeLink({
    required this.fromWorldId,
    required this.edge,
    required this.toWorldId,
    required this.entryPoint,
  });

  /// World the player must be standing in for the link to apply.
  final String fromWorldId;

  /// Boundary of [fromWorldId] that triggers the transition.
  final SceneEdge edge;

  /// World the player travels to.
  final String toWorldId;

  /// Player component position in [toWorldId] where the player arrives.
  final WorldPoint entryPoint;

  /// Whether this link describes an exit from [worldId].
  bool appliesTo(String worldId) => worldId == fromWorldId;
}
