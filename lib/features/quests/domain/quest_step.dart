/// One ordered objective inside a quest.
///
/// Pure Dart value object: identity plus the player-facing objective text. The
/// text is authored content; the domain only stores and compares it.
final class QuestStep {
  QuestStep({required String id, required String objective})
    : id = id.trim(),
      objective = objective.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.objective.isEmpty) {
      throw ArgumentError.value(objective, 'objective', 'must not be empty');
    }
  }

  /// Stable identity of the step within its quest.
  final String id;

  /// Player-facing objective line for this step.
  final String objective;

  @override
  bool operator ==(Object other) =>
      other is QuestStep && other.id == id && other.objective == objective;

  @override
  int get hashCode => Object.hash(id, objective);

  @override
  String toString() => 'QuestStep($id, $objective)';
}
