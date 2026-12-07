import 'world_bounds.dart';
import 'world_npc_facing.dart';
import 'world_point.dart';

/// Immutable, validated axis-aligned interaction trigger in world space.
///
/// Zones are not collision geometry: the player can walk through them. They
/// describe where a prompt should become available and what activating the
/// prompt does. A zone has exactly one destination:
///
/// - a dialogue zone opens a dialogue sequence ([dialogueId]); or
/// - a scene zone changes world ([targetRegionId] and [targetEntryPoint]), for
///   example a shop door or an interior exit mat.
///
/// The type is pure Dart and carries no rendering or engine dependency.
final class WorldInteractionZone {
  /// Creates a dialogue zone.
  WorldInteractionZone({
    required String id,
    required this.bounds,
    required String dialogueId,
    required String promptLabel,
  }) : id = id.trim(),
       dialogueId = dialogueId.trim(),
       promptLabel = promptLabel.trim(),
       targetRegionId = null,
       targetEntryPoint = null,
       facing = WorldNpcFacing.down {
    _validateIdentity(this.id, promptLabel);
    if (this.dialogueId!.isEmpty) {
      throw ArgumentError.value(dialogueId, 'dialogueId', 'must not be empty');
    }
  }

  /// Creates a zone that changes the active world when activated.
  ///
  /// [facing] is the direction the player faces after arriving in
  /// [targetRegionId]; it defaults to [WorldNpcFacing.down].
  WorldInteractionZone.scene({
    required String id,
    required this.bounds,
    required String targetRegionId,
    required this.targetEntryPoint,
    required String promptLabel,
    this.facing = WorldNpcFacing.down,
  }) : id = id.trim(),
       dialogueId = null,
       promptLabel = promptLabel.trim(),
       targetRegionId = targetRegionId.trim() {
    _validateIdentity(this.id, promptLabel);
    if (this.targetRegionId!.isEmpty) {
      throw ArgumentError.value(
        targetRegionId,
        'targetRegionId',
        'must not be empty',
      );
    }
    final entryPoint = targetEntryPoint!;
    if (!entryPoint.isFinite) {
      throw ArgumentError.value(
        entryPoint,
        'targetEntryPoint',
        'must be finite',
      );
    }
  }

  static void _validateIdentity(String id, String promptLabel) {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (promptLabel.trim().isEmpty) {
      throw ArgumentError.value(
        promptLabel,
        'promptLabel',
        'must not be empty',
      );
    }
  }

  /// Stable identity of the trigger within a world definition.
  final String id;

  /// Axis-aligned trigger area.
  final WorldBounds bounds;

  /// Identity of the dialogue sequence opened by this trigger.
  ///
  /// `null` for a scene zone.
  final String? dialogueId;

  /// Text shown on the interaction prompt, for example `Read sign`.
  final String promptLabel;

  /// Region the engine switches to when this zone is activated.
  ///
  /// `null` for a dialogue zone.
  final String? targetRegionId;

  /// Player component position inside [targetRegionId] on arrival.
  ///
  /// `null` for a dialogue zone.
  final WorldPoint? targetEntryPoint;

  /// Direction the player faces after arriving in [targetRegionId].
  ///
  /// Only meaningful for scene zones; dialogue zones keep the default.
  final WorldNpcFacing facing;

  /// Whether activating this zone changes the active world.
  bool get isSceneTransition => targetRegionId != null;

  /// Whether [point] lies inside or on the edge of this zone.
  bool contains(WorldPoint point) => bounds.contains(point);

  @override
  String toString() => 'WorldInteractionZone($id, $bounds)';
}
