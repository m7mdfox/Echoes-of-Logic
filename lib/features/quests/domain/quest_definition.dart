import 'quest_step.dart';

/// Immutable, validated quest loaded from authored content.
///
/// Pure Dart: no Flutter, Flame, `dart:ui`, `drift`, serialization or other
/// feature imports. A quest has an identity, a display name and at least one
/// step with a unique id.
final class QuestDefinition {
  QuestDefinition({
    required String id,
    required String displayName,
    required Iterable<QuestStep> steps,
  }) : id = id.trim(),
       displayName = displayName.trim(),
       _steps = List<QuestStep>.unmodifiable(steps) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.displayName.isEmpty) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'must not be empty',
      );
    }
    if (_steps.isEmpty) {
      throw ArgumentError.value(steps, 'steps', 'must not be empty');
    }
    final seenStepIds = <String>{};
    for (final step in _steps) {
      if (!seenStepIds.add(step.id)) {
        throw ArgumentError.value(
          step.id,
          'steps',
          'must not contain duplicate step ids',
        );
      }
    }
  }

  /// Stable identity used by dialogue triggers and save data.
  final String id;

  /// Player-facing quest name.
  final String displayName;

  final List<QuestStep> _steps;

  /// Ordered objectives. Unmodifiable; step ids are unique.
  List<QuestStep> get steps => _steps;

  /// Index of [stepId] within [steps], or `null` when the step is not authored.
  int? indexOfStep(String stepId) {
    for (var index = 0; index < _steps.length; index++) {
      if (_steps[index].id == stepId) {
        return index;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (other is! QuestDefinition ||
        other.id != id ||
        other.displayName != displayName ||
        other.steps.length != steps.length) {
      return false;
    }
    for (var index = 0; index < steps.length; index++) {
      if (other.steps[index] != steps[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(id, displayName, Object.hashAll(steps));

  @override
  String toString() => 'QuestDefinition($id, ${steps.length} steps)';
}
