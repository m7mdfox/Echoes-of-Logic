/// One authored ACT choice offered during a boss encounter.
///
/// ACT is content, not a hard-coded boss branch: an enemy opts in by declaring
/// one or more choices. Each choice adds Spare progress and reports a short
/// battle-log line, so repeated acts can move the encounter toward a spare.
final class CombatActDefinition {
  CombatActDefinition({
    required String id,
    required String label,
    required String logLine,
    required this.mercyGain,
  }) : id = id.trim(),
       label = label.trim(),
       logLine = logLine.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.label.isEmpty) {
      throw ArgumentError.value(label, 'label', 'must not be empty');
    }
    if (this.logLine.isEmpty) {
      throw ArgumentError.value(logLine, 'logLine', 'must not be empty');
    }
    if (mercyGain <= 0) {
      throw ArgumentError.value(mercyGain, 'mercyGain', 'must be positive');
    }
  }

  final String id;
  final String label;
  final String logLine;

  /// Spare progress added when this ACT is chosen.
  final int mercyGain;

  @override
  bool operator ==(Object other) =>
      other is CombatActDefinition &&
      other.id == id &&
      other.label == label &&
      other.logLine == logLine &&
      other.mercyGain == mercyGain;

  @override
  int get hashCode => Object.hash(id, label, logLine, mercyGain);

  @override
  String toString() => 'CombatActDefinition($id)';
}
