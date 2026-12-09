import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/debug_providers.dart';
import '../../inventory/application/inventory_controller.dart';
import '../../inventory/domain/item_effect.dart';
import '../domain/combat_action.dart';
import '../domain/combat_engine.dart';
import '../domain/combat_fixtures.dart';
import '../domain/combat_phase.dart';
import '../domain/combat_skill_definition.dart';
import '../domain/combat_state.dart';
import '../domain/combatant_stats.dart';
import '../domain/encounter_registry.dart';
import '../domain/enemy_definition.dart';

/// Owns the active combat encounter for the application.
///
/// The controller is the only place that combines the pure [CombatEngine] with
/// inventory effects. It never imports Flame or exposes components.
final class CombatController extends Notifier<CombatState?> {
  final CombatEngine _engine = const CombatEngine();

  @override
  CombatState? build() => null;

  void startDebugEncounter({bool guardianRecruited = false}) {
    state = const CombatEngine().startEncounter(
      encounterId: 'debug_watercooler',
      enemy: watercooler,
      playerStats: pathmerePlayerStats,
      guardianStats: guardianRecruited ? pathmerePlayerStats : null,
      guardianRecruited: guardianRecruited,
      skills: pathmereSkills,
    );
  }

  void startEncounter({
    required String encounterId,
    required EnemyDefinition enemy,
    required PlayerCombatStats playerStats,
    PlayerCombatStats? guardianStats,
    bool guardianRecruited = false,
    required Iterable<CombatSkillDefinition> skills,
  }) {
    state = _engine.startEncounter(
      encounterId: encounterId,
      enemy: enemy,
      playerStats: playerStats,
      guardianStats: guardianStats,
      guardianRecruited: guardianRecruited,
      skills: skills,
    );
  }

  /// Starts the encounter registered for an authored overworld [enemyId].
  ///
  /// [guardianRecruited] controls whether the Guardian participates. Returns
  /// `false` without touching the active encounter when the registry has no
  /// entry, so an unknown or stale enemy can never open a battle.
  bool startEncounterById(
    String enemyId, {
    bool guardianRecruited = false,
    EnemyDefinition? enemy,
    Iterable<CombatSkillDefinition>? skills,
  }) {
    if (enemy != null) {
      state = _engine.startEncounter(
        encounterId: _encounterIdFor(enemy.id),
        enemy: enemy,
        playerStats: pathmerePlayerStats,
        guardianStats: pathmerePlayerStats,
        guardianRecruited: guardianRecruited,
        skills: skills ?? pathmereSkills,
      );
      return true;
    }
    final encounter = encounterForEnemyId(
      enemyId,
      guardianRecruited: guardianRecruited,
    );
    if (encounter == null) {
      return false;
    }
    state = encounter;
    return true;
  }

  String _encounterIdFor(String enemyId) => switch (enemyId) {
    'pathmere_boss' => 'pathmere_axiom_warden',
    _ => 'pathmere_$enemyId',
  };

  void performBasicFight() {
    _perform(const BasicFightAction());
  }

  void performSkill(String skillId) {
    _perform(UseSkillAction(skillId));
  }

  void performAct(String actId) {
    _perform(ActAction(actId));
  }

  void performMercy() {
    _perform(const MercyAction());
  }

  /// Consumes [itemId] through the inventory and applies its healing to combat.
  void performItem(String itemId) {
    final current = state;
    if (current == null || current.isTerminal) {
      return;
    }
    final inventoryState = ref.read(inventoryControllerProvider);
    final carried = inventoryState.stacks.any(
      (stack) => stack.item.id == itemId,
    );
    if (!carried) {
      return;
    }

    final inventory = ref.read(inventoryControllerProvider.notifier);
    inventory.select(itemId);
    final effect = inventory.consumeSelected();
    if (effect is RestoreHealthEffect) {
      _apply(
        _engine.applyPlayerAction(
          current,
          UseItemAction(itemId, healAmount: effect.amount),
        ),
      );
      return;
    }
    if (effect is RestoreStaminaEffect) {
      _apply(
        _engine.applyPlayerAction(
          current,
          UseItemAction(itemId, restoreStamina: effect.amount),
        ),
      );
    }
  }

  /// Accepts the result of the Flame dodge-box run.
  void completeDodge({required int hitsTaken}) {
    final current = state;
    if (current == null) {
      return;
    }
    _apply(_engine.applyDodgeOutcome(current, hitsTaken: hitsTaken));
  }

  void endEncounter() {
    state = null;
  }

  void _perform(CombatAction action) {
    final current = state;
    if (current == null || current.isTerminal) {
      return;
    }
    _apply(_engine.applyPlayerAction(current, action));
  }

  /// Applies a resolved combat state, enforcing the debug invincibility rule.
  void _apply(CombatState? next) {
    if (next == null) {
      state = null;
      return;
    }
    if (!ref.read(debugInvincibilityProvider)) {
      state = next;
      return;
    }
    final player = next.playerStats.hp < 1
        ? next.playerStats.withHp(1)
        : next.playerStats;
    final guardian = next.guardianStats.hp < 1
        ? next.guardianStats.withHp(1)
        : next.guardianStats;
    state = next.phase == CombatPhase.defeat
        ? next.copyWith(
            playerStats: player,
            guardianStats: guardian,
            phase: CombatPhase.playerTurn,
            clearActiveAttackPattern: true,
            statusMessage: 'QA invincibility held the party at 1 HP.',
          )
        : next.copyWith(playerStats: player, guardianStats: guardian);
  }
}
