import 'attack_pattern_definition.dart';
import 'combat_phase.dart';
import 'combat_skill_definition.dart';
import 'combatant_stats.dart';
import 'enemy_definition.dart';

/// Immutable snapshot of one combat encounter.
final class CombatState {
  CombatState({
    required String encounterId,
    required this.enemy,
    required this.playerStats,
    required this.enemyStats,
    required Iterable<CombatSkillDefinition> skills,
    required this.phase,
    required this.turnNumber,
    required this.activeAttackPattern,
    required this.statusMessage,
  }) : encounterId = encounterId.trim(),
       _skills = List<CombatSkillDefinition>.unmodifiable(skills) {
    if (this.encounterId.isEmpty) {
      throw ArgumentError.value(
        encounterId,
        'encounterId',
        'must not be empty',
      );
    }
    if (turnNumber < 1) {
      throw ArgumentError.value(turnNumber, 'turnNumber', 'must be positive');
    }
    if (phase == CombatPhase.enemyDodge && activeAttackPattern == null) {
      throw ArgumentError.value(
        activeAttackPattern,
        'activeAttackPattern',
        'is required during enemyDodge',
      );
    }
    if (phase != CombatPhase.enemyDodge && activeAttackPattern != null) {
      throw ArgumentError.value(
        activeAttackPattern,
        'activeAttackPattern',
        'must be null outside enemyDodge',
      );
    }
  }

  final String encounterId;
  final EnemyDefinition enemy;
  final PlayerCombatStats playerStats;
  final EnemyCombatStats enemyStats;
  final List<CombatSkillDefinition> _skills;
  final CombatPhase phase;
  final int turnNumber;
  final AttackPatternDefinition? activeAttackPattern;
  final String statusMessage;

  List<CombatSkillDefinition> get skills => _skills;

  bool get isTerminal =>
      phase == CombatPhase.victory ||
      phase == CombatPhase.spared ||
      phase == CombatPhase.defeat;

  bool get canSpare => enemyStats.isSpared;

  CombatState copyWith({
    PlayerCombatStats? playerStats,
    EnemyCombatStats? enemyStats,
    CombatPhase? phase,
    int? turnNumber,
    AttackPatternDefinition? activeAttackPattern,
    bool clearActiveAttackPattern = false,
    String? statusMessage,
  }) {
    return CombatState(
      encounterId: encounterId,
      enemy: enemy,
      playerStats: playerStats ?? this.playerStats,
      enemyStats: enemyStats ?? this.enemyStats,
      skills: _skills,
      phase: phase ?? this.phase,
      turnNumber: turnNumber ?? this.turnNumber,
      activeAttackPattern: clearActiveAttackPattern
          ? null
          : (activeAttackPattern ?? this.activeAttackPattern),
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CombatState &&
      other.encounterId == encounterId &&
      other.enemy == enemy &&
      other.playerStats == playerStats &&
      other.enemyStats == enemyStats &&
      other.phase == phase &&
      other.turnNumber == turnNumber &&
      other.activeAttackPattern == activeAttackPattern &&
      other.statusMessage == statusMessage &&
      _sameSkills(other._skills);

  bool _sameSkills(List<CombatSkillDefinition> other) {
    if (other.length != _skills.length) {
      return false;
    }
    for (var index = 0; index < _skills.length; index++) {
      if (other[index] != _skills[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    encounterId,
    enemy,
    playerStats,
    enemyStats,
    Object.hashAll(_skills),
    phase,
    turnNumber,
    activeAttackPattern,
    statusMessage,
  );

  @override
  String toString() =>
      'CombatState($encounterId, ${phase.name}, turn: $turnNumber)';
}
