import 'dart:ui' show Offset, Rect;

import 'world_point.dart';
import 'world_size.dart';
import 'world_solid_area.dart';

/// Immutable, validated placement of an overworld enemy in a world.
///
/// The placement describes where the enemy sits and how large its contact
/// footprint is. It is a trigger, not collision geometry: the engine reports
/// contact and the application starts a battle, while the player's movement is
/// never blocked by it. Enemy content itself is addressed by [enemyId] through
/// the combat registry, so the exploration domain does not depend on combat.
///
/// [hitboxRect] uses `dart:ui` geometry only (no widgets, Flame or rendering),
/// matching the geometry types the engine already works in.
final class WorldEnemyPlacement {
  WorldEnemyPlacement({
    required String id,
    required String enemyId,
    required this.position,
    required this.hitboxSize,
    String? displayName,
  }) : id = id.trim(),
       enemyId = enemyId.trim(),
       displayName = displayName?.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.enemyId.isEmpty) {
      throw ArgumentError.value(enemyId, 'enemyId', 'must not be empty');
    }
    if (!position.isFinite) {
      throw ArgumentError.value(position, 'position', 'must be finite');
    }
    if (this.displayName != null && this.displayName!.isEmpty) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'must not be blank',
      );
    }
  }

  /// Stable identity of this placement within a world definition.
  final String id;

  /// Registry key of the encounter content this enemy starts.
  final String enemyId;

  /// Contact centre in world coordinates.
  final WorldPoint position;

  /// Contact footprint centred on [position].
  final WorldSize hitboxSize;

  /// Optional player-facing name; combat content names the enemy too.
  final String? displayName;

  /// Contact area centred on [position].
  Rect get hitboxRect => Rect.fromCenter(
    center: Offset(position.x, position.y),
    width: hitboxSize.width,
    height: hitboxSize.height,
  );

  /// Whether this footprint overlaps [solid].
  ///
  /// Touching edges do not count: authored enemies may sit flush against a
  /// wall as long as they never share any area with it.
  bool overlaps(WorldSolidArea solid) {
    final rect = hitboxRect;
    return rect.left < solid.right &&
        rect.right > solid.left &&
        rect.top < solid.bottom &&
        rect.bottom > solid.top;
  }

  @override
  bool operator ==(Object other) =>
      other is WorldEnemyPlacement &&
      other.id == id &&
      other.enemyId == enemyId &&
      other.position == position &&
      other.hitboxSize == hitboxSize &&
      other.displayName == displayName;

  @override
  int get hashCode =>
      Object.hash(id, enemyId, position, hitboxSize, displayName);

  @override
  String toString() => 'WorldEnemyPlacement($id, $enemyId, $position)';
}
