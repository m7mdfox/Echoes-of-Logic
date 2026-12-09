import 'attack_pattern_definition.dart';
import 'combat_act_definition.dart';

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
    Iterable<CombatActDefinition> acts = const <CombatActDefinition>[],
  }) : id = id.trim(),
       name = name.trim(),
       _attackPatterns = List<AttackPatternDefinition>.unmodifiable(
         attackPatterns,
       ),
       _acts = List<CombatActDefinition>.unmodifiable(acts) {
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
    final actIds = <String>{};
    for (final act in _acts) {
      if (!actIds.add(act.id)) {
        throw ArgumentError.value(
          act.id,
          'acts',
          'must not contain duplicate ids',
        );
      }
    }
  }

  final String id;
  final String name;
  final int maxHp;
  final int spareThreshold;
  final int mercyGain;
  final int baseAttackDamage;
  final List<AttackPatternDefinition> _attackPatterns;
  final List<CombatActDefinition> _acts;

  List<AttackPatternDefinition> get attackPatterns => _attackPatterns;

  /// Authored ACT choices; empty for enemies without a talk-down path.
  List<CombatActDefinition> get acts => _acts;

  /// The ACT with [actId], or `null` when this enemy has no such choice.
  CombatActDefinition? actById(String actId) {
    for (final act in _acts) {
      if (act.id == actId) {
        return act;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (other is! EnemyDefinition ||
        other.id != id ||
        other.name != name ||
        other.maxHp != maxHp ||
        other.spareThreshold != spareThreshold ||
        other.mercyGain != mercyGain ||
        other.baseAttackDamage != baseAttackDamage ||
        other._attackPatterns.length != _attackPatterns.length ||
        other._acts.length != _acts.length) {
      return false;
    }
    for (var index = 0; index < _attackPatterns.length; index++) {
      if (other._attackPatterns[index] != _attackPatterns[index]) {
        return false;
      }
    }
    for (var index = 0; index < _acts.length; index++) {
      if (other._acts[index] != _acts[index]) {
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
    Object.hashAll(_acts),
  );

  @override
  String toString() => 'EnemyDefinition($id)';
}
