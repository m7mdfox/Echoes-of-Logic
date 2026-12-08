import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/dodge_simulation.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_action.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_engine.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_state.dart';
import 'package:echoes_of_logic/features/combat/domain/combatant_stats.dart';
import 'package:echoes_of_logic/features/combat/domain/enemy_definition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = CombatEngine();

  AttackPatternDefinition _pattern() => AttackPatternDefinition(
        id: 'first',
        durationSeconds: 1,
        boxWidth: 100,
        boxHeight: 100,
        projectileDamage: 2,
        invulnerabilitySeconds: 0.5,
        projectiles: <DodgeProjectileSpawn>[
          DodgeProjectileSpawn(
            spawnTimeSeconds: 0,
            startX: 0,
            startY: 0,
            velocityX: 0,
            velocityY: 0,
            radius: 5,
          ),
        ],
      );

  EnemyDefinition enemy({int maxHp = 100}) => EnemyDefinition(
        id: 'test_enemy',
        name: 'Test Node',
        maxHp: maxHp,
        spareThreshold: 100,
        mercyGain: 50,
        baseAttackDamage: 2,
        attackPatterns: <AttackPatternDefinition>[_pattern()],
      );

  CombatSkillDefinition skill() => CombatSkillDefinition(
        id: 'pulse',
        name: 'Pulse',
        description: 'A test ability.',
        staminaCost: 8,
        damage: 8,
      );

  CombatState start({
    int protagonistHp = 20,
    int guardianHp = 15,
    int guardianStamina = 20,
  }) =>
      engine.startEncounter(
        encounterId: 'party_test',
        enemy: enemy(),
        playerStats: PlayerCombatStats(
          hp: protagonistHp,
          maxHp: 20,
          stamina: 20,
          maxStamina: 20,
        ),
        guardianStats: PlayerCombatStats(
          hp: guardianHp,
          maxHp: 15,
          stamina: guardianStamina,
          maxStamina: 20,
        ),
        guardianRecruited: true,
        skills: <CombatSkillDefinition>[skill()],
      );

  test('protagonist acts first', () {
    final state = start();
    expect(state.activePartyMember, CombatPartyMember.protagonist);
    expect(state.phase, CombatPhase.playerTurn);
  });

  test('guardian turn starts only after protagonist action resolves', () {
    final next = engine.applyPlayerAction(start(), const BasicFightAction());
    expect(next.activePartyMember, CombatPartyMember.guardian);
    expect(next.phase, CombatPhase.playerTurn);
  });

  test('guardian executes the player-selected action', () {
    var state = engine.applyPlayerAction(start(), const BasicFightAction());
    final enemyHpBeforeGuardian = state.enemyStats.hp;
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.enemyStats.hp, enemyHpBeforeGuardian - 4);
    expect(state.phase, CombatPhase.enemyDodge);
  });

  test('guardian skill affects guardian stamina, not protagonist stamina', () {
    var state = engine.applyPlayerAction(start(), const BasicFightAction());
    state = engine.applyPlayerAction(state, UseSkillAction('pulse'));
    expect(state.guardianStats.stamina, 12);
    expect(state.playerStats.stamina, 20);
  });

  test('guardian item heals guardian HP, not protagonist HP', () {
    var state = engine.applyPlayerAction(
      start(protagonistHp: 10, guardianHp: 5),
      const BasicFightAction(),
    );
    state = engine.applyPlayerAction(
      state,
      UseItemAction('herb', healAmount: 4),
    );
    expect(state.guardianStats.hp, 9);
    expect(state.playerStats.hp, 10);
  });

  test('enemy turn starts only after both party members finish', () {
    var state = engine.applyPlayerAction(start(), const BasicFightAction());
    expect(state.phase, CombatPhase.playerTurn);
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.phase, CombatPhase.enemyDodge);
  });

  test('incapacitated guardian turn is skipped without blocking enemy turn', () {
    var state = engine.applyPlayerAction(
      start(guardianHp: 0),
      const BasicFightAction(),
    );
    expect(state.phase, CombatPhase.enemyDodge);
    expect(state.activePartyMember, CombatPartyMember.protagonist);
  });

  test('victory works when enemy is defeated by guardian action', () {
    var state = engine.applyPlayerAction(
      start(),
      const BasicFightAction(),
    );
    // Make enemy low enough for guardian to defeat.
    state = state.copyWith(
      enemyStats: state.enemyStats.copyWith(hp: 4),
    );
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.phase, CombatPhase.victory);
    expect(state.isTerminal, isTrue);
  });

  test('turn number increments only after enemy dodge completes', () {
    var state = engine.applyPlayerAction(start(), const BasicFightAction());
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.turnNumber, 1);
    state = engine.applyDodgeOutcome(state, hitsTaken: 0);
    expect(state.turnNumber, 2);
    expect(state.activePartyMember, CombatPartyMember.protagonist);
  });
}
