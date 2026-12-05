/// One quest's progress as stored in a save.
///
/// This is a persistence value object: the status is kept as the stable string
/// form of the quest status enum, so the save layer never imports the quest
/// feature. Resolving [questId] back into authored content belongs to the quest
/// domain, and an id that no longer exists is dropped on restore.
final class SaveQuestEntry {
  SaveQuestEntry({
    required String questId,
    required String status,
    required this.stepIndex,
  }) : questId = questId.trim(),
       status = status.trim() {
    if (this.questId.isEmpty) {
      throw ArgumentError.value(questId, 'questId', 'must not be empty');
    }
    if (!allowedStatuses.contains(this.status)) {
      throw ArgumentError.value(
        status,
        'status',
        'must be one of ${allowedStatuses.join(', ')}',
      );
    }
    if (stepIndex < 0) {
      throw ArgumentError.value(stepIndex, 'stepIndex', 'must not be negative');
    }
  }

  /// Status strings this entry accepts; they mirror `QuestStatus.name`.
  static const List<String> allowedStatuses = <String>[
    'notStarted',
    'active',
    'completed',
  ];

  /// Stable content identity of the quest.
  final String questId;

  /// Progress state, one of [allowedStatuses].
  final String status;

  /// Zero-based index of the current (or final) step.
  final int stepIndex;

  @override
  bool operator ==(Object other) =>
      other is SaveQuestEntry &&
      other.questId == questId &&
      other.status == status &&
      other.stepIndex == stepIndex;

  @override
  int get hashCode => Object.hash(questId, status, stepIndex);

  @override
  String toString() => 'SaveQuestEntry($questId, $status, $stepIndex)';
}
