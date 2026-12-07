import 'world_bounds.dart';
import 'world_enemy_placement.dart';
import 'world_interaction_zone.dart';
import 'world_npc_placement.dart';
import 'world_point.dart';
import 'world_solid_area.dart';

/// Format-independent description of a playable world.
///
/// This is the single authoritative source of a world's geometry: its bounds,
/// the player's spawn point and its solid areas. It holds only what the game
/// needs today and carries no file-format, Flutter, `dart:ui` or Flame
/// dependency.
///
/// Construction validates the definition's own invariants. The spawn's
/// collision body cannot be checked here because that needs player geometry, so
/// `PlayerSpawnValidator` checks it in the engine load path.
final class WorldDefinition {
  WorldDefinition({
    required this.id,
    required this.bounds,
    required this.spawnPoint,
    Iterable<WorldSolidArea> solidAreas = const <WorldSolidArea>[],
    Iterable<WorldInteractionZone> interactionZones =
        const <WorldInteractionZone>[],
    Iterable<WorldNpcPlacement> npcPlacements = const <WorldNpcPlacement>[],
    Iterable<WorldEnemyPlacement> enemyPlacements =
        const <WorldEnemyPlacement>[],
    this.backgroundImageAsset,
    this.displayName,
    this.objectiveLabel,
  }) : _solidAreas = List<WorldSolidArea>.unmodifiable(solidAreas),
       _interactionZones = List<WorldInteractionZone>.unmodifiable(
         interactionZones,
       ),
       _npcPlacements = List<WorldNpcPlacement>.unmodifiable(npcPlacements),
       _enemyPlacements = List<WorldEnemyPlacement>.unmodifiable(
         enemyPlacements,
       ) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (!bounds.contains(spawnPoint)) {
      throw ArgumentError.value(
        spawnPoint,
        'spawnPoint',
        'must be inside the world bounds $bounds',
      );
    }
    final seen = <WorldSolidArea>{};
    for (final area in _solidAreas) {
      if (!seen.add(area)) {
        throw ArgumentError.value(
          area,
          'solidAreas',
          'must not contain exact duplicates',
        );
      }
    }
    final seenInteractionIds = <String>{};
    for (final zone in _interactionZones) {
      if (!seenInteractionIds.add(zone.id)) {
        throw ArgumentError.value(
          zone.id,
          'interactionZones',
          'must not contain duplicate ids',
        );
      }
    }
    final seenNpcIds = <String>{};
    for (final placement in _npcPlacements) {
      if (!seenNpcIds.add(placement.id)) {
        throw ArgumentError.value(
          placement.id,
          'npcPlacements',
          'must not contain duplicate ids',
        );
      }
      if (!bounds.contains(placement.position)) {
        throw ArgumentError.value(
          placement.position,
          'npcPlacements',
          'must be inside the world bounds $bounds',
        );
      }
    }
    final seenEnemyIds = <String>{};
    for (final placement in _enemyPlacements) {
      if (!seenEnemyIds.add(placement.id)) {
        throw ArgumentError.value(
          placement.id,
          'enemyPlacements',
          'must not contain duplicate ids',
        );
      }
      final rect = placement.hitboxRect;
      if (rect.left < bounds.left ||
          rect.right > bounds.right ||
          rect.top < bounds.top ||
          rect.bottom > bounds.bottom) {
        throw ArgumentError.value(
          placement.position,
          'enemyPlacements',
          'hitbox must be inside the world bounds $bounds',
        );
      }
      for (final area in _solidAreas) {
        if (placement.overlaps(area)) {
          throw ArgumentError.value(
            placement.id,
            'enemyPlacements',
            'hitbox must not overlap a solid area',
          );
        }
      }
    }
    _requireNonBlankLabel(displayName, 'displayName');
    _requireNonBlankLabel(objectiveLabel, 'objectiveLabel');
  }

  static void _requireNonBlankLabel(String? value, String name) {
    if (value != null && value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'must not be blank');
    }
  }

  /// Stable identity of the world, used to tell definitions apart.
  final String id;

  final WorldBounds bounds;

  /// Player component position (visual center) where the player starts.
  final WorldPoint spawnPoint;

  final List<WorldSolidArea> _solidAreas;
  final List<WorldInteractionZone> _interactionZones;
  final List<WorldNpcPlacement> _npcPlacements;
  final List<WorldEnemyPlacement> _enemyPlacements;

  /// Optional asset path of a background map image rendered by the engine.
  ///
  /// When `null`, the engine uses its procedural placeholder backdrop. The
  /// domain layer only stores the path string; loading and ownership live in
  /// the engine/application layers.
  final String? backgroundImageAsset;

  /// Optional player-facing region name shown by the overworld HUD.
  ///
  /// `null` means the world content does not name its region; presentation then
  /// falls back to whatever else is authored. The domain only stores the text.
  final String? displayName;

  /// Optional player-facing objective line shown by the overworld HUD.
  ///
  /// `null` when no objective is authored yet; no objective state is tracked
  /// here because quest tracking is not implemented.
  final String? objectiveLabel;

  /// Solid areas in definition order. Overlapping areas are allowed; exact
  /// duplicates are rejected by the constructor.
  List<WorldSolidArea> get solidAreas => _solidAreas;

  /// Interaction triggers in definition order. Unmodifiable; zone IDs are
  /// unique within a definition. Zones are walkable and are not collision
  /// geometry.
  List<WorldInteractionZone> get interactionZones => _interactionZones;

  /// Authored NPC placements in definition order. Unmodifiable; placement IDs
  /// are unique and every position lies inside [bounds]. Collision footprints
  /// remain ordinary [solidAreas] entries.
  List<WorldNpcPlacement> get npcPlacements => _npcPlacements;

  /// Authored overworld enemies in definition order. Unmodifiable; placement
  /// IDs are unique, every hitbox lies inside [bounds] and no hitbox overlaps a
  /// solid area. Enemies are contact triggers, not collision geometry.
  List<WorldEnemyPlacement> get enemyPlacements => _enemyPlacements;
}
