import 'combat_action.dart';
import 'combat_phase.dart';
import 'combat_skill_definition.dart';
import 'combat_state.dart';
import 'combatant_stats.dart';
import 'enemy_definition.dart';
import 'status_effect.dart';

/// Which combatant a status effect targets.
enum CombatStatusTarget { protagonist, guardian, enemy }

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

  /// Applies or refreshes a registered status effect on [target].
  ///
  /// The engine does not advance the turn here, so content code and tests can
  /// seed an encounter deterministically.
  CombatState applyStatusEffect(
    CombatState state, {
    required CombatStatusTarget target,
    required String effectId,
    int? durationTurns,
  }) {
    final effect = StatusEffectRegistry.byId(effectId);
    if (effect == null) {
      throw ArgumentError.value(effectId, 'effectId', 'is not registered');
    }
    final current = _statusesFor(state, target);
    final applied = StatusEffectRegistry.apply(
      current: current,
      effectId: effectId,
      durationTurns: durationTurns,
    );
    return _withStatuses(
      state,
      target,
      applied,
    ).copyWith(statusMessage: effect.applyMessage(_targetName(state, target)));
  }

  /// Applies one player action while the encounter is in [CombatPhase.playerTurn].
  ///
  /// Throws [StateError] when the phase is not `playerTurn`. A sleeping actor
  /// loses the turn and the status ticks down. A skill with an insufficient
  /// stamina cost returns the same phase with a status message and does not
  /// advance the turn. Otherwise the turn advances to the other party member,
  /// or to the enemy dodge phase once both have acted.
  CombatState applyPlayerAction(CombatState state, CombatAction action) {
    if (state.phase != CombatPhase.playerTurn) {
      throw StateError(
        'Player actions are only valid during playerTurn, not ${state.phase}.',
      );
    }

    final active = state.activePartyMember;
    final activeStatuses = _statusesFor(
      state,
      active == CombatPartyMember.protagonist
          ? CombatStatusTarget.protagonist
          : CombatStatusTarget.guardian,
    );

    if (StatusEffectRegistry.preventsAction(activeStatuses)) {
      final tick = tickStatusEffects(activeStatuses);
      final skipped = _withStatuses(
        state,
        active == CombatPartyMember.protagonist
            ? CombatStatusTarget.protagonist
            : CombatStatusTarget.guardian,
        tick.remaining,
      );
      final message = _appendExpired(
        '${_actorName(active)} is asleep and skips the turn.',
        tick.expired,
        _actorName(active),
      );
      return _advanceTurn(skipped.copyWith(statusMessage: message), active);
    }

    final workingState = active == CombatPartyMember.protagonist
        ? state
        : state.copyWith(
            playerStats: state.guardianStats,
            playerStatusEffects: state.guardianStatusEffects,
          );

    // Skill resource check belongs to the acting party member.
    if (action is UseSkillAction) {
      final skill = _skillById(state, action.skillId);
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
            guardianStatusEffects: result.playerStatusEffects,
            playerStatusEffects: state.playerStatusEffects,
          );

    if (resolved.isTerminal) {
      return resolved;
    }

    final tick = tickStatusEffects(activeStatuses);
    resolved = _withStatuses(
      resolved,
      active == CombatPartyMember.protagonist
          ? CombatStatusTarget.protagonist
          : CombatStatusTarget.guardian,
      tick.remaining,
    );
    if (tick.expired.isNotEmpty) {
      resolved = resolved.copyWith(
        statusMessage: _appendExpired(
          resolved.statusMessage,
          tick.expired,
          _actorName(active),
        ),
      );
    }

    return _advanceTurn(resolved, active);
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

    final damage = scaledDamage(
      hitsTaken * pattern.projectileDamage,
      outgoingMultiplier: StatusEffectRegistry.outgoingMultiplier(
        state.enemyStatusEffects,
      ),
      incomingMultiplier: StatusEffectRegistry.incomingMultiplier(
        state.playerStatusEffects,
      ),
    );
    final player = state.playerStats.takeDamage(damage);
    final tick = tickStatusEffects(state.enemyStatusEffects);
    final enemyTicked = state.copyWith(enemyStatusEffects: tick.remaining);
    if (player.isDefeated) {
      return enemyTicked.copyWith(
        playerStats: player,
        phase: CombatPhase.defeat,
        clearActiveAttackPattern: true,
        statusMessage: _appendExpired(
          'You were defeated.',
          tick.expired,
          state.enemy.name,
        ),
      );
    }

    final message = _appendExpired(
      hitsTaken == 0 ? 'You avoided every attack.' : 'You took $damage damage.',
      tick.expired,
      state.enemy.name,
    );
    return enemyTicked.copyWith(
      playerStats: player,
      phase: CombatPhase.playerTurn,
      turnNumber: state.turnNumber + 1,
      clearActiveAttackPattern: true,
      activePartyMember: CombatPartyMember.protagonist,
      statusMessage: message,
    );
  }

  CombatSkillDefinition _skillById(CombatState state, String skillId) {
    for (final candidate in state.skills) {
      if (candidate.id == skillId) {
        return candidate;
      }
    }
    throw StateError('Unknown combat skill "$skillId".');
  }

  CombatState _useSkill(CombatState state, UseSkillAction action) {
    final skill = _skillById(state, action.skillId);
    if (state.playerStats.stamina < skill.staminaCost) {
      return state.copyWith(
        statusMessage: 'Not enough Stamina for ${skill.name}.',
      );
    }

    final player = state.playerStats.withStamina(
      state.playerStats.stamina - skill.staminaCost,
    );
    var resolved = _strike(
      state.copyWith(playerStats: player),
      damage: skill.damage,
      message: '${skill.name} hits the ${state.enemy.name}.',
    );
    final effectId = skill.inflictStatusEffectId;
    if (effectId != null && !resolved.isTerminal) {
      final effect = StatusEffectRegistry.byId(effectId);
      if (effect == null) {
        throw StateError('Unknown status effect "$effectId".');
      }
      resolved =
          applyStatusEffect(
            resolved,
            target: CombatStatusTarget.enemy,
            effectId: effectId,
            durationTurns: skill.inflictDurationTurns,
          ).copyWith(
            statusMessage:
                '${skill.name} hits the ${state.enemy.name}. '
                '${effect.applyMessage(state.enemy.name)}',
          );
    }
    return resolved;
  }

  CombatState _useItem(CombatState state, UseItemAction action) {
    final player = action.restoreStamina > 0
        ? state.playerStats.restoreStamina(action.restoreStamina)
        : state.playerStats.restoreHealth(action.healAmount);
    final recovered = action.restoreStamina > 0 ? 'Stamina' : 'HP';
    return state.copyWith(
      playerStats: player,
      statusMessage: 'You use ${action.itemId} and recover $recovered.',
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
    final scaled = scaledDamage(
      damage,
      outgoingMultiplier: StatusEffectRegistry.outgoingMultiplier(
        state.playerStatusEffects,
      ),
      incomingMultiplier: StatusEffectRegistry.incomingMultiplier(
        state.enemyStatusEffects,
      ),
    );
    final enemy = state.enemyStats.takeDamage(scaled);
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
    if (StatusEffectRegistry.preventsAction(state.enemyStatusEffects)) {
      final tick = tickStatusEffects(state.enemyStatusEffects);
      return state.copyWith(
        phase: CombatPhase.playerTurn,
        turnNumber: state.turnNumber + 1,
        clearActiveAttackPattern: true,
        activePartyMember: CombatPartyMember.protagonist,
        enemyStatusEffects: tick.remaining,
        statusMessage: _appendExpired(
          'The ${state.enemy.name} is asleep and skips its turn.',
          tick.expired,
          state.enemy.name,
        ),
      );
    }
    final patterns = state.enemy.attackPatterns;
    final pattern = patterns[(state.turnNumber - 1) % patterns.length];
    return state.copyWith(
      phase: CombatPhase.enemyDodge,
      activeAttackPattern: pattern,
      statusMessage: '${state.enemy.name} attacks. Dodge!',
    );
  }

  CombatState _advanceTurn(CombatState resolved, CombatPartyMember active) {
    if (resolved.isTerminal) {
      return resolved;
    }

    if (!resolved.guardianRecruited) {
      return _beginDodge(
        resolved.copyWith(activePartyMember: CombatPartyMember.protagonist),
      );
    }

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

  List<StatusEffectInstance> _statusesFor(
    CombatState state,
    CombatStatusTarget target,
  ) => switch (target) {
    CombatStatusTarget.protagonist => state.playerStatusEffects,
    CombatStatusTarget.guardian => state.guardianStatusEffects,
    CombatStatusTarget.enemy => state.enemyStatusEffects,
  };

  CombatState _withStatuses(
    CombatState state,
    CombatStatusTarget target,
    Iterable<StatusEffectInstance> effects,
  ) => switch (target) {
    CombatStatusTarget.protagonist => state.copyWith(
      playerStatusEffects: effects,
    ),
    CombatStatusTarget.guardian => state.copyWith(
      guardianStatusEffects: effects,
    ),
    CombatStatusTarget.enemy => state.copyWith(enemyStatusEffects: effects),
  };

  String _targetName(CombatState state, CombatStatusTarget target) =>
      switch (target) {
        CombatStatusTarget.protagonist => 'The protagonist',
        CombatStatusTarget.guardian => 'The Guardian',
        CombatStatusTarget.enemy => state.enemy.name,
      };

  String _actorName(CombatPartyMember member) =>
      member == CombatPartyMember.guardian ? 'The Guardian' : 'The protagonist';

  String _appendExpired(
    String message,
    List<IStatusEffect> expired,
    String targetName,
  ) {
    var result = message;
    for (final effect in expired) {
      result = '$result ${effect.expireMessage(targetName)}';
    }
    return result;
  }
}
