import 'combat_action.dart';
import 'combat_phase.dart';
import 'combat_skill_definition.dart';
import 'combat_state.dart';
import 'combatant_stats.dart';
import 'enemy_definition.dart';

/// Pure, deterministic combat state transitions.
///
/// No randomness, timers, Flutter or Flame types enter this reducer. The dodge
/// simulation reports how many projectiles hit; this class converts that into
/// damage and the next turn.
final class CombatEngine {
  const CombatEngine();

  /// Damage dealt by the basic FIGHT action.
  static const int basicDamage = 4;

  CombatState startEncounter({
    required String encounterId,
    required EnemyDefinition enemy,
    required PlayerCombatStats playerStats,
    required Iterable<CombatSkillDefinition> skills,
  }) {
    return CombatState(
      encounterId: encounterId,
      enemy: enemy,
      playerStats: playerStats,
      enemyStats: EnemyCombatStats(
        hp: enemy.maxHp,
        maxHp: enemy.maxHp,
        spare: 0,
        spareThreshold: enemy.spareThreshold,
      ),
      skills: skills,
      phase: CombatPhase.playerTurn,
      turnNumber: 1,
      activeAttackPattern: null,
      statusMessage: 'A ${enemy.name} blocks the way.',
    );
  }

  /// Applies one player action while the encounter is in [CombatPhase.playerTurn].
  ///
  /// Throws [StateError] when the phase is not `playerTurn`. A skill with an
  /// insufficient stamina cost returns the same phase with a status message.
  CombatState applyPlayerAction(CombatState state, CombatAction action) {
    if (state.phase != CombatPhase.playerTurn) {
      throw StateError(
        'Player actions are only valid during playerTurn, not ${state.phase}.',
      );
    }

    return switch (action) {
      BasicFightAction() => _strike(
        state,
        damage: basicDamage,
        message: 'You strike the ${state.enemy.name}.',
      ),
      UseSkillAction() => _useSkill(state, action),
      UseItemAction() => _useItem(state, action),
      MercyAction() => _mercy(state),
    };
  }

  /// Applies the dodge-box result while the encounter is in
  /// [CombatPhase.enemyDodge], then advances to the next player turn or defeat.
  CombatState applyDodgeOutcome(CombatState state, {required int hitsTaken}) {
    if (state.phase != CombatPhase.enemyDodge) {
      throw StateError(
        'Dodge outcomes are only valid during enemyDodge, not ${state.phase}.',
      );
    }
    if (hitsTaken < 0) {
      throw ArgumentError.value(hitsTaken, 'hitsTaken', 'must not be negative');
    }
    final pattern = state.activeAttackPattern;
    if (pattern == null) {
      throw StateError('enemyDodge requires an active attack pattern.');
    }

    final damage = hitsTaken * pattern.projectileDamage;
    final player = state.playerStats.takeDamage(damage);
    if (player.isDefeated) {
      return state.copyWith(
        playerStats: player,
        phase: CombatPhase.defeat,
        clearActiveAttackPattern: true,
        statusMessage: 'You were defeated.',
      );
    }

    return state.copyWith(
      playerStats: player,
      phase: CombatPhase.playerTurn,
      turnNumber: state.turnNumber + 1,
      clearActiveAttackPattern: true,
      statusMessage: hitsTaken == 0
          ? 'You avoided every attack.'
          : 'You took $damage damage.',
    );
  }

  CombatState _useSkill(CombatState state, UseSkillAction action) {
    CombatSkillDefinition? skill;
    for (final candidate in state.skills) {
      if (candidate.id == action.skillId) {
        skill = candidate;
        break;
      }
    }
    if (skill == null) {
      throw StateError('Unknown combat skill "${action.skillId}".');
    }
    if (state.playerStats.stamina < skill.staminaCost) {
      return state.copyWith(
        statusMessage: 'Not enough Stamina for ${skill.name}.',
      );
    }

    final player = state.playerStats.withStamina(
      state.playerStats.stamina - skill.staminaCost,
    );
    return _strike(
      state.copyWith(playerStats: player),
      damage: skill.damage,
      message: '${skill.name} hits the ${state.enemy.name}.',
    );
  }

  CombatState _useItem(CombatState state, UseItemAction action) {
    final player = state.playerStats.restoreHealth(action.healAmount);
    return _beginDodge(
      state.copyWith(
        playerStats: player,
        statusMessage: 'You use ${action.itemId} and recover HP.',
      ),
    );
  }

  CombatState _mercy(CombatState state) {
    final enemy = state.enemyStats.addSpare(state.enemy.mercyGain);
    if (enemy.isSpared) {
      return state.copyWith(
        enemyStats: enemy,
        phase: CombatPhase.spared,
        clearActiveAttackPattern: true,
        statusMessage: 'The ${state.enemy.name} is spared.',
      );
    }
    return _beginDodge(
      state.copyWith(
        enemyStats: enemy,
        statusMessage: 'You offer mercy to the ${state.enemy.name}.',
      ),
    );
  }

  CombatState _strike(
    CombatState state, {
    required int damage,
    required String message,
  }) {
    final enemy = state.enemyStats.takeDamage(damage);
    if (enemy.isDefeated) {
      return state.copyWith(
        enemyStats: enemy,
        phase: CombatPhase.victory,
        clearActiveAttackPattern: true,
        statusMessage: 'The ${state.enemy.name} is defeated.',
      );
    }
    return _beginDodge(
      state.copyWith(enemyStats: enemy, statusMessage: message),
    );
  }

  CombatState _beginDodge(CombatState state) {
    final patterns = state.enemy.attackPatterns;
    final pattern = patterns[(state.turnNumber - 1) % patterns.length];
    return state.copyWith(
      phase: CombatPhase.enemyDodge,
      activeAttackPattern: pattern,
      statusMessage: '${state.enemy.name} attacks. Dodge!',
    );
  }
}
