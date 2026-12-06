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
  }) : id = id.trim(),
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
  }

  final String id;
  final String name;
  final String description;
  final int staminaCost;
  final int damage;

  @override
  bool operator ==(Object other) =>
      other is CombatSkillDefinition &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.staminaCost == staminaCost &&
      other.damage == damage;

  @override
  int get hashCode => Object.hash(id, name, description, staminaCost, damage);

  @override
  String toString() => 'CombatSkillDefinition($id)';
}
