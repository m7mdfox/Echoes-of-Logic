import 'quest_status.dart';

/// Persisted and in-memory progress of one quest.
///
/// [stepIndex] is the step the player is currently working on while [status] is
/// [QuestStatus.active]. A completed quest keeps the index of its final step so
/// the value stays inside the definition's bounds.
final class QuestProgress {
  QuestProgress({
    required String questId,
    required this.status,
    this.stepIndex = 0,
  }) : questId = questId.trim() {
    if (this.questId.isEmpty) {
      throw ArgumentError.value(questId, 'questId', 'must not be empty');
    }
    if (stepIndex < 0) {
      throw ArgumentError.value(stepIndex, 'stepIndex', 'must not be negative');
    }
  }

  /// Identity of the quest this progress belongs to.
  final String questId;

  final QuestStatus status;

  /// Zero-based index of the current (or final) step.
  final int stepIndex;

  QuestProgress copyWith({QuestStatus? status, int? stepIndex}) =>
      QuestProgress(
        questId: questId,
        status: status ?? this.status,
        stepIndex: stepIndex ?? this.stepIndex,
      );

  @override
  bool operator ==(Object other) =>
      other is QuestProgress &&
      other.questId == questId &&
      other.status == status &&
      other.stepIndex == stepIndex;

  @override
  int get hashCode => Object.hash(questId, status, stepIndex);

  @override
  String toString() => 'QuestProgress($questId, ${status.name}, $stepIndex)';
}
