import 'world_npc_facing.dart';
import 'world_point.dart';

/// Immutable, validated placement of a non-player character in a world.
///
/// The placement describes where the character stands, which way it faces and
/// how tall it should render. Collision remains ordinary `WorldSolidArea`
/// geometry, so the exploration domain does not depend on Flame components.
final class WorldNpcPlacement {
  WorldNpcPlacement({
    required String id,
    required String characterId,
    required this.position,
    required this.facing,
    required this.displayHeight,
  }) : id = id.trim(),
       characterId = characterId.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.characterId.isEmpty) {
      throw ArgumentError.value(
        characterId,
        'characterId',
        'must not be empty',
      );
    }
    if (!position.isFinite) {
      throw ArgumentError.value(position, 'position', 'must be finite');
    }
    if (!displayHeight.isFinite || displayHeight <= 0) {
      throw ArgumentError.value(
        displayHeight,
        'displayHeight',
        'must be positive and finite',
      );
    }
  }

  /// Stable identity of this placement within a world definition.
  final String id;

  /// Character manifest id used to load the NPC's animation resources.
  final String characterId;

  /// Visual center of the NPC in world coordinates.
  final WorldPoint position;

  final WorldNpcFacing facing;

  /// Rendered height in world units, used to derive a consistent sprite scale.
  final double displayHeight;

  @override
  bool operator ==(Object other) =>
      other is WorldNpcPlacement &&
      other.id == id &&
      other.characterId == characterId &&
      other.position == position &&
      other.facing == facing &&
      other.displayHeight == displayHeight;

  @override
  int get hashCode =>
      Object.hash(id, characterId, position, facing, displayHeight);

  @override
  String toString() =>
      'WorldNpcPlacement($id, $characterId, $position, ${facing.name}, '
      '$displayHeight)';
}
