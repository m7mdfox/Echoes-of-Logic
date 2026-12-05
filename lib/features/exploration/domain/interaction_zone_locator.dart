import 'world_interaction_zone.dart';
import 'world_point.dart';

/// Finds the interaction zone containing a world-space point.
///
/// Zones are checked in definition order. When zones overlap, the first
/// authored zone wins; that keeps authored priority explicit and deterministic.
final class InteractionZoneLocator {
  const InteractionZoneLocator();

  WorldInteractionZone? locate(
    Iterable<WorldInteractionZone> zones,
    WorldPoint point,
  ) {
    for (final zone in zones) {
      if (zone.contains(point)) {
        return zone;
      }
    }
    return null;
  }
}
