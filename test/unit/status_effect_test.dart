import 'dart:io';

import 'package:echoes_of_logic/data/serialization/ability_json_codec.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_action.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_engine.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_state.dart';
import 'package:echoes_of_logic/features/combat/domain/status_effect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = CombatEngine();

  CombatState start({
    bool guardianRecruited = false,
    Iterable<CombatSkillDefinition> skills = const <CombatSkillDefinition>[],
  }) => engine.startEncounter(
    encounterId: 'status_test',
    enemy: watercooler,
    playerStats: pathmerePlayerStats,
    guardianStats: pathmerePlayerStats,
    guardianRecruited: guardianRecruited,
    skills: skills,
  );

  CombatSkillDefinition ability(String id) {
    final source = File(
      'assets/game_data/abilities/$id.json',
    ).readAsStringSync();
    return const AbilityJsonCodec().decode(source);
  }

  test('Sleep skips exactly three turns and then expires', () {
    var state = start(guardianRecruited: true);
    state = engine.applyStatusEffect(
      state,
      target: CombatStatusTarget.protagonist,
      effectId: 'sleep',
      durationTurns: 3,
    );
    expect(state.playerStatusEffects.single.badgeLabel, 'SLEEP (3)');

    for (var turn = 1; turn <= 3; turn++) {
      state = state.copyWith(activePartyMember: CombatPartyMember.protagonist);
      state = engine.applyPlayerAction(state, const BasicFightAction());

      expect(state.enemyStats.hp, watercooler.maxHp);
      if (turn < 3) {
        expect(state.playerStatusEffects.single.remainingTurns, 3 - turn);
      } else {
        expect(state.playerStatusEffects, isEmpty);
        expect(state.statusMessage, contains('wakes from Sleep'));
      }
    }
  });

  test('Weakness halves outgoing damage for three turns then expires', () {
    var state = start();
    state = engine.applyStatusEffect(
      state,
      target: CombatStatusTarget.protagonist,
      effectId: 'weakness',
      durationTurns: 3,
    );

    for (var turn = 1; turn <= 3; turn++) {
      final before = state.enemyStats.hp;
      state = engine.applyPlayerAction(state, const BasicFightAction());
      expect(before - state.enemyStats.hp, 2);
      state = engine.applyDodgeOutcome(state, hitsTaken: 0);
    }

    expect(state.playerStatusEffects, isEmpty);
    expect(state.enemyStats.hp, watercooler.maxHp - 6);
  });

  test('Axiom Dampen applies Weakness and halves enemy dodge damage', () {
    final dampen = ability('axiom_dampen');
    var state = start(skills: <CombatSkillDefinition>[dampen]);

    state = engine.applyPlayerAction(state, UseSkillAction('axiom_dampen'));

    expect(state.playerStats.stamina, 14);
    expect(state.enemyStats.hp, watercooler.maxHp - 3);
    expect(state.enemyStatusEffects.single.id, 'weakness');
    expect(state.enemyStatusEffects.single.remainingTurns, 2);

    expect(state.phase, CombatPhase.enemyDodge);
    state = engine.applyDodgeOutcome(state, hitsTaken: 1);
    expect(state.playerStats.hp, 19);
    expect(state.enemyStatusEffects.single.remainingTurns, 1);

    state = engine.applyPlayerAction(state, const BasicFightAction());
    state = engine.applyDodgeOutcome(state, hitsTaken: 1);
    expect(state.playerStats.hp, 18);
    expect(state.enemyStatusEffects, isEmpty);
  });

  test('Sleep Vector skips two enemy turns, then the enemy attacks', () {
    final sleepVector = ability('sleep_vector');
    var state = start(skills: <CombatSkillDefinition>[sleepVector]);

    state = engine.applyPlayerAction(state, UseSkillAction('sleep_vector'));
    expect(state.playerStats.stamina, 10);
    expect(state.enemyStats.hp, watercooler.maxHp);
    expect(state.phase, CombatPhase.playerTurn);
    expect(state.enemyStatusEffects.single.remainingTurns, 1);
    expect(state.statusMessage, contains('skips its turn'));

    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.phase, CombatPhase.playerTurn);
    expect(state.enemyStatusEffects, isEmpty);
    expect(state.turnNumber, 3);
    expect(state.statusMessage, contains('wakes from Sleep'));

    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.phase, CombatPhase.enemyDodge);
  });

  test('reapplying a status refreshes its duration without stacking', () {
    var state = start();
    state = engine.applyStatusEffect(
      state,
      target: CombatStatusTarget.enemy,
      effectId: 'weakness',
      durationTurns: 2,
    );
    state = engine.applyStatusEffect(
      state,
      target: CombatStatusTarget.enemy,
      effectId: 'weakness',
      durationTurns: 2,
    );

    expect(state.enemyStatusEffects, hasLength(1));
    expect(state.enemyStatusEffects.single.remainingTurns, 2);
    expect(state.enemyStatusEffects.single.badgeLabel, 'WEAKNESS (2)');
  });

  test('a positive attack still deals at least one damage when weakened', () {
    expect(scaledDamage(1, outgoingMultiplier: 0.5), 1);
    expect(scaledDamage(0, outgoingMultiplier: 0.5), 0);
  });
}
