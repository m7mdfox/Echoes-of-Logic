import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/quest_definition.dart';
import '../domain/quest_progress.dart';
import '../domain/quest_status.dart';

/// Quest that starts active when a new game begins.
///
/// No NPC quest-giver exists yet, so the initial Chapter 1 quest is active from
/// world load; dialogue only completes its steps.
const String initialActiveQuestId = 'pathmere_chapter_1';

/// Loaded quest definitions plus the player's progress.
final class QuestState {
  const QuestState({
    this.definitions = const <QuestDefinition>[],
    this.progressByQuestId = const <String, QuestProgress>{},
  });

  /// Authored quests, in content order. Empty until content loads.
  final List<QuestDefinition> definitions;

  /// Progress by `QuestDefinition.id`; unmodifiable.
  final Map<String, QuestProgress> progressByQuestId;

  /// Whether quest content has been loaded.
  bool get isLoaded => definitions.isNotEmpty;

  /// Progress for [questId], or `null` when the quest has no progress.
  QuestProgress? progressFor(String questId) => progressByQuestId[questId];

  /// Objective line of the active quest's current step, or `null` when no quest
  /// is active.
  ///
  /// Only one quest can be active at a time today, so the first active quest in
  /// content order wins. An index outside the definition is ignored rather than
  /// thrown, keeping a corrupt restore from breaking the HUD.
  String? get activeObjectiveLabel {
    for (final definition in definitions) {
      final progress = progressByQuestId[definition.id];
      if (progress == null || progress.status != QuestStatus.active) {
        continue;
      }
      if (progress.stepIndex >= definition.steps.length) {
        continue;
      }
      return definition.steps[progress.stepIndex].objective;
    }
    return null;
  }

  QuestState _withProgress(Map<String, QuestProgress> progress) => QuestState(
    definitions: definitions,
    progressByQuestId: Map<String, QuestProgress>.unmodifiable(progress),
  );
}

/// Owns quest progress for the running game.
///
/// Application layer only: it depends on pure quest domain types and never on
/// dialogue, save or UI code. Dialogue and saving call into it, not the other
/// way round.
final class QuestController extends Notifier<QuestState> {
  @override
  QuestState build() => const QuestState();

  /// Loads [definitions] and applies [restoredProgress] that still match them.
  ///
  /// Restored entries whose quest no longer exists, or whose step index is out
  /// of bounds, are dropped instead of failing the session. After that, the
  /// initial quest becomes active unless it already has restored progress
  /// (including a completed one, so continuing never restarts the quest).
  void initialize(
    List<QuestDefinition> definitions, {
    Iterable<QuestProgress> restoredProgress = const <QuestProgress>[],
  }) {
    final progress = <String, QuestProgress>{};
    for (final restored in restoredProgress) {
      final definition = _definitionIn(definitions, restored.questId);
      if (definition == null || restored.stepIndex >= definition.steps.length) {
        continue;
      }
      progress[restored.questId] = restored;
    }
    final initial = _definitionIn(definitions, initialActiveQuestId);
    if (initial != null && !progress.containsKey(initialActiveQuestId)) {
      progress[initialActiveQuestId] = QuestProgress(
        questId: initialActiveQuestId,
        status: QuestStatus.active,
      );
    }
    state = QuestState(
      definitions: List<QuestDefinition>.unmodifiable(definitions),
      progressByQuestId: Map<String, QuestProgress>.unmodifiable(progress),
    );
  }

  /// Advances [questId] when [stepId] is its current active step.
  ///
  /// Idempotent: an unknown quest, a quest that is not active, a step that does
  /// not match the current objective, or a repeated call after completion all
  /// leave the state unchanged. Completing the final step moves the quest to
  /// [QuestStatus.completed].
  void recordObjective(String questId, String stepId) {
    final definition = _definitionIn(state.definitions, questId);
    final progress = state.progressByQuestId[questId];
    if (definition == null ||
        progress == null ||
        progress.status != QuestStatus.active ||
        progress.stepIndex >= definition.steps.length ||
        definition.steps[progress.stepIndex].id != stepId) {
      return;
    }
    final nextIndex = progress.stepIndex + 1;
    final updated = nextIndex >= definition.steps.length
        ? progress.copyWith(status: QuestStatus.completed)
        : progress.copyWith(stepIndex: nextIndex);
    final progressById = Map<String, QuestProgress>.of(state.progressByQuestId)
      ..[questId] = updated;
    state = state._withProgress(progressById);
  }

  /// Clears progress and re-activates the initial quest for a new game.
  ///
  /// Loaded definitions are kept, so a new game does not foreclose quest
  /// content; calling this before [initialize] is a no-op on an empty state.
  void reset() {
    initialize(state.definitions);
  }

  QuestDefinition? _definitionIn(
    List<QuestDefinition> definitions,
    String questId,
  ) {
    for (final definition in definitions) {
      if (definition.id == questId) {
        return definition;
      }
    }
    return null;
  }
}
