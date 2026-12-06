import 'world_bounds.dart';
import 'world_point.dart';

/// Immutable, validated axis-aligned interaction trigger in world space.
///
/// Zones are not collision geometry: the player can walk through them. They
/// describe where a prompt should become available and which dialogue should
/// open. The type is pure Dart and carries no rendering or engine dependency.
final class WorldInteractionZone {
  WorldInteractionZone({
    required String id,
    required this.bounds,
    required String dialogueId,
    required String promptLabel,
  }) : id = id.trim(),
       dialogueId = dialogueId.trim(),
       promptLabel = promptLabel.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.dialogueId.isEmpty) {
      throw ArgumentError.value(dialogueId, 'dialogueId', 'must not be empty');
    }
    if (this.promptLabel.isEmpty) {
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
  final String dialogueId;

  /// Text shown on the interaction prompt, for example `Read sign`.
  final String promptLabel;

  /// Whether [point] lies inside or on the edge of this zone.
  bool contains(WorldPoint point) => bounds.contains(point);

  @override
  String toString() => 'WorldInteractionZone($id, $bounds)';
}
