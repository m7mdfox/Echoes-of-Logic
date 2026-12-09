/// A player special ability available during combat.
///
/// Pure Dart: definitions are data, not executable behavior. `CombatEngine`
/// applies the damage and stamina cost deterministically.
final class CombatSkillDefinition {
  CombatSkillDefinition({
    required String id,
    required String name,
    required String description,
    required this.staminaCost,
    required this.damage,
    String? inflictStatusEffectId,
    this.inflictDurationTurns,
  }) : id = id.trim(),
       inflictStatusEffectId = inflictStatusEffectId?.trim(),
       name = name.trim(),
       description = description.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (this.description.isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'must not be empty',
      );
    }
    if (staminaCost < 0) {
      throw ArgumentError.value(
        staminaCost,
        'staminaCost',
        'must not be negative',
      );
    }
    if (damage < 0) {
      throw ArgumentError.value(damage, 'damage', 'must not be negative');
    }
    if (this.inflictStatusEffectId != null &&
        this.inflictStatusEffectId!.isEmpty) {
      throw ArgumentError.value(
        inflictStatusEffectId,
        'inflictStatusEffectId',
        'must not be empty when supplied',
      );
    }
    if (inflictDurationTurns != null && inflictDurationTurns! < 1) {
      throw ArgumentError.value(
        inflictDurationTurns,
        'inflictDurationTurns',
        'must be positive when supplied',
      );
    }
  }

  final String id;
  final String name;
  final String description;
  final int staminaCost;
  final int damage;

  /// Optional status id applied to the enemy after the hit.
  final String? inflictStatusEffectId;

  /// Optional custom duration; the status default is used when omitted.
  final int? inflictDurationTurns;

  @override
  bool operator ==(Object other) =>
      other is CombatSkillDefinition &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.staminaCost == staminaCost &&
      other.damage == damage &&
      other.inflictStatusEffectId == inflictStatusEffectId &&
      other.inflictDurationTurns == inflictDurationTurns;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    staminaCost,
    damage,
    inflictStatusEffectId,
    inflictDurationTurns,
  );

  @override
  String toString() => 'CombatSkillDefinition($id)';
}
