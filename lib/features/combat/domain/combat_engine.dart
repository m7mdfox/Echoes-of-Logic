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
    PlayerCombatStats? guardianStats,
    bool guardianRecruited = false,
    required Iterable<CombatSkillDefinition> skills,
  }) {
    return CombatState(
      encounterId: encounterId,
      enemy: enemy,
      playerStats: playerStats,
      guardianStats: guardianRecruited
          ? (guardianStats ?? playerStats)
          : playerStats,
      guardianRecruited: guardianRecruited,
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
      activePartyMember: CombatPartyMember.protagonist,
    );
  }

  /// Applies one player action while the encounter is in [CombatPhase.playerTurn].
  ///
  /// Throws [StateError] when the phase is not `playerTurn`. A skill with an
  /// insufficient stamina cost returns the same phase with a status message and
  /// does not advance the turn. Otherwise the turn advances to the other party
  /// member, or to the enemy dodge phase once both have acted.
  CombatState applyPlayerAction(CombatState state, CombatAction action) {
    if (state.phase != CombatPhase.playerTurn) {
      throw StateError(
        'Player actions are only valid during playerTurn, not ${state.phase}.',
      );
    }

    final active = state.activePartyMember;
    final workingState = active == CombatPartyMember.protagonist
        ? state
        : state.copyWith(playerStats: state.guardianStats);

    // Skill resource check belongs to the acting party member.
    if (action is UseSkillAction) {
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
      final actorStats = active == CombatPartyMember.protagonist
          ? state.playerStats
          : state.guardianStats;
      if (actorStats.stamina < skill.staminaCost) {
        return state.copyWith(
          statusMessage: 'Not enough Stamina for ${skill.name}.',
        );
      }
    }

    final result = switch (action) {
      BasicFightAction() => _strike(
        workingState,
        damage: basicDamage,
        message: 'You strike the ${state.enemy.name}.',
      ),
      ActAction() => _act(workingState, action),
      UseSkillAction() => _useSkill(workingState, action),
      UseItemAction() => _useItem(workingState, action),
      MercyAction() => _mercy(workingState),
    };

    // Map the acting member's stats back to the correct slot.
    var resolved = active == CombatPartyMember.protagonist
        ? result
        : result.copyWith(
            guardianStats: result.playerStats,
            playerStats: state.playerStats,
          );

    if (resolved.isTerminal) {
      return resolved;
    }

    if (!state.guardianRecruited) {
      return _beginDodge(
        resolved.copyWith(activePartyMember: CombatPartyMember.protagonist),
      );
    }

    // Advance the party turn sequence.
    if (active == CombatPartyMember.protagonist) {
      if (resolved.guardianStats.isDefeated) {
        return _beginDodge(
          resolved.copyWith(activePartyMember: CombatPartyMember.protagonist),
        );
      }
      return resolved.copyWith(
        activePartyMember: CombatPartyMember.guardian,
        statusMessage: resolved.statusMessage,
      );
    }

    return _beginDodge(
      resolved.copyWith(activePartyMember: CombatPartyMember.protagonist),
    );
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
      activePartyMember: CombatPartyMember.protagonist,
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
    return state.copyWith(
      playerStats: player,
      statusMessage: 'You use ${action.itemId} and recover HP.',
    );
  }

  CombatState _act(CombatState state, ActAction action) {
    final act = state.enemy.actById(action.actId);
    if (act == null) {
      throw StateError('Unknown combat ACT "${action.actId}".');
    }
    final enemy = state.enemyStats.addSpare(act.mercyGain);
    final ready = enemy.isSpared
        ? ' The ${state.enemy.name} is ready to be spared.'
        : '';
    return state.copyWith(
      enemyStats: enemy,
      statusMessage: '${act.logLine}$ready',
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
    return state.copyWith(
      enemyStats: enemy,
      statusMessage: 'You offer mercy to the ${state.enemy.name}.',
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
    return state.copyWith(enemyStats: enemy, statusMessage: message);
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
