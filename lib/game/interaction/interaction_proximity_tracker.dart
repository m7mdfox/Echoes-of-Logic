import '../../features/exploration/domain/interaction_zone_locator.dart';
import '../../features/exploration/domain/world_interaction_zone.dart';
import '../../features/exploration/domain/world_point.dart';

/// Result of one proximity update.
final class InteractionTransition {
  const InteractionTransition({required this.previous, required this.current});

  final WorldInteractionZone? previous;
  final WorldInteractionZone? current;

  /// Whether the active zone identity changed since the previous update.
  bool get changed => previous?.id != current?.id;
}

/// Tracks which interaction zone contains the player and reports transitions.
///
/// The tracker is engine-adjacent but pure Dart: it works with domain zones and
/// world points only, so entry/exit behaviour can be tested without Flame.
final class InteractionProximityTracker {
  InteractionProximityTracker({
    required Iterable<WorldInteractionZone> zones,
    InteractionZoneLocator locator = const InteractionZoneLocator(),
  }) : _zones = List<WorldInteractionZone>.unmodifiable(zones),
       _locator = locator;

  final List<WorldInteractionZone> _zones;
  final InteractionZoneLocator _locator;
  WorldInteractionZone? _activeZone;

  /// The zone containing the last queried point, or `null`.
  WorldInteractionZone? get activeZone => _activeZone;

  /// Locates the current zone and reports the previous/current transition.
  InteractionTransition update(WorldPoint point) {
    final previous = _activeZone;
    final current = _locator.locate(_zones, point);
    _activeZone = current;
    return InteractionTransition(previous: previous, current: current);
  }
}
