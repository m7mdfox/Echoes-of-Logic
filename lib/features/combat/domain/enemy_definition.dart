import 'attack_pattern_definition.dart';

/// Authored definition of one combat enemy.
final class EnemyDefinition {
  EnemyDefinition({
    required String id,
    required String name,
    required this.maxHp,
    required this.spareThreshold,
    required this.mercyGain,
    required this.baseAttackDamage,
    required Iterable<AttackPatternDefinition> attackPatterns,
  }) : id = id.trim(),
       name = name.trim(),
       _attackPatterns = List<AttackPatternDefinition>.unmodifiable(
         attackPatterns,
       ) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (maxHp <= 0) {
      throw ArgumentError.value(maxHp, 'maxHp', 'must be positive');
    }
    if (spareThreshold <= 0) {
      throw ArgumentError.value(
        spareThreshold,
        'spareThreshold',
        'must be positive',
      );
    }
    if (mercyGain <= 0) {
      throw ArgumentError.value(mercyGain, 'mercyGain', 'must be positive');
    }
    if (baseAttackDamage <= 0) {
      throw ArgumentError.value(
        baseAttackDamage,
        'baseAttackDamage',
        'must be positive',
      );
    }
    if (_attackPatterns.isEmpty) {
      throw ArgumentError.value(
        attackPatterns,
        'attackPatterns',
        'must not be empty',
      );
    }
  }

  final String id;
  final String name;
  final int maxHp;
  final int spareThreshold;
  final int mercyGain;
  final int baseAttackDamage;
  final List<AttackPatternDefinition> _attackPatterns;

  List<AttackPatternDefinition> get attackPatterns => _attackPatterns;

  @override
  bool operator ==(Object other) {
    if (other is! EnemyDefinition ||
        other.id != id ||
        other.name != name ||
        other.maxHp != maxHp ||
        other.spareThreshold != spareThreshold ||
        other.mercyGain != mercyGain ||
        other.baseAttackDamage != baseAttackDamage ||
        other._attackPatterns.length != _attackPatterns.length) {
      return false;
    }
    for (var index = 0; index < _attackPatterns.length; index++) {
      if (other._attackPatterns[index] != _attackPatterns[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    maxHp,
    spareThreshold,
    mercyGain,
    baseAttackDamage,
    Object.hashAll(_attackPatterns),
  );

  @override
  String toString() => 'EnemyDefinition($id)';
}
