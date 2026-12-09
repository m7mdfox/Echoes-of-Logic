import 'attack_pattern_definition.dart';
import 'combat_phase.dart';
import 'combat_skill_definition.dart';
import 'combatant_stats.dart';
import 'enemy_definition.dart';
import 'status_effect.dart';

/// Immutable snapshot of one combat encounter.
final class CombatState {
  CombatState({
    required String encounterId,
    required this.enemy,
    required this.playerStats,
    required this.guardianStats,
    this.guardianRecruited = false,
    required this.enemyStats,
    required Iterable<CombatSkillDefinition> skills,
    required this.phase,
    required this.turnNumber,
    required this.activeAttackPattern,
    required this.statusMessage,
    this.activePartyMember = CombatPartyMember.protagonist,
    Iterable<StatusEffectInstance> playerStatusEffects =
        const <StatusEffectInstance>[],
    Iterable<StatusEffectInstance> guardianStatusEffects =
        const <StatusEffectInstance>[],
    Iterable<StatusEffectInstance> enemyStatusEffects =
        const <StatusEffectInstance>[],
  }) : encounterId = encounterId.trim(),
       _skills = List<CombatSkillDefinition>.unmodifiable(skills),
       playerStatusEffects = List<StatusEffectInstance>.unmodifiable(
         playerStatusEffects,
       ),
       guardianStatusEffects = List<StatusEffectInstance>.unmodifiable(
         guardianStatusEffects,
       ),
       enemyStatusEffects = List<StatusEffectInstance>.unmodifiable(
         enemyStatusEffects,
       ) {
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
  final PlayerCombatStats guardianStats;
  final bool guardianRecruited;
  final EnemyCombatStats enemyStats;
  final List<CombatSkillDefinition> _skills;
  final CombatPhase phase;
  final int turnNumber;
  final AttackPatternDefinition? activeAttackPattern;
  final String statusMessage;
  final CombatPartyMember activePartyMember;
  final List<StatusEffectInstance> playerStatusEffects;
  final List<StatusEffectInstance> guardianStatusEffects;
  final List<StatusEffectInstance> enemyStatusEffects;

  List<CombatSkillDefinition> get skills => _skills;

  bool get isTerminal =>
      phase == CombatPhase.victory ||
      phase == CombatPhase.spared ||
      phase == CombatPhase.defeat;

  bool get canSpare => enemyStats.isSpared;

  CombatState copyWith({
    PlayerCombatStats? playerStats,
    PlayerCombatStats? guardianStats,
    bool? guardianRecruited,
    EnemyCombatStats? enemyStats,
    CombatPhase? phase,
    int? turnNumber,
    AttackPatternDefinition? activeAttackPattern,
    bool clearActiveAttackPattern = false,
    String? statusMessage,
    CombatPartyMember? activePartyMember,
    Iterable<StatusEffectInstance>? playerStatusEffects,
    Iterable<StatusEffectInstance>? guardianStatusEffects,
    Iterable<StatusEffectInstance>? enemyStatusEffects,
  }) {
    return CombatState(
      encounterId: encounterId,
      enemy: enemy,
      playerStats: playerStats ?? this.playerStats,
      guardianStats: guardianStats ?? this.guardianStats,
      guardianRecruited: guardianRecruited ?? this.guardianRecruited,
      enemyStats: enemyStats ?? this.enemyStats,
      skills: _skills,
      phase: phase ?? this.phase,
      turnNumber: turnNumber ?? this.turnNumber,
      activeAttackPattern: clearActiveAttackPattern
          ? null
          : (activeAttackPattern ?? this.activeAttackPattern),
      statusMessage: statusMessage ?? this.statusMessage,
      activePartyMember: activePartyMember ?? this.activePartyMember,
      playerStatusEffects: playerStatusEffects ?? this.playerStatusEffects,
      guardianStatusEffects:
          guardianStatusEffects ?? this.guardianStatusEffects,
      enemyStatusEffects: enemyStatusEffects ?? this.enemyStatusEffects,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CombatState &&
      other.encounterId == encounterId &&
      other.enemy == enemy &&
      other.playerStats == playerStats &&
      other.guardianStats == guardianStats &&
      other.guardianRecruited == guardianRecruited &&
      other.enemyStats == enemyStats &&
      other.phase == phase &&
      other.turnNumber == turnNumber &&
      other.activeAttackPattern == activeAttackPattern &&
      other.activePartyMember == activePartyMember &&
      other.statusMessage == statusMessage &&
      _sameEffects(other.playerStatusEffects, playerStatusEffects) &&
      _sameEffects(other.guardianStatusEffects, guardianStatusEffects) &&
      _sameEffects(other.enemyStatusEffects, enemyStatusEffects) &&
      _sameSkills(other._skills);

  bool _sameEffects(
    List<StatusEffectInstance> other,
    List<StatusEffectInstance> current,
  ) {
    if (other.length != current.length) {
      return false;
    }
    for (var index = 0; index < current.length; index++) {
      if (other[index] != current[index]) {
        return false;
      }
    }
    return true;
  }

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
    guardianStats,
    guardianRecruited,
    activePartyMember,
    Object.hashAll(playerStatusEffects),
    Object.hashAll(guardianStatusEffects),
    Object.hashAll(enemyStatusEffects),
  );

  @override
  String toString() =>
      'CombatState($encounterId, ${phase.name}, turn: $turnNumber)';
}

/// Identifies which party member currently selects an action.
enum CombatPartyMember { protagonist, guardian }
