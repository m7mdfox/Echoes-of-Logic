import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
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

  DodgeProjectileSpawn projectile() => DodgeProjectileSpawn(
    spawnTimeSeconds: 0,
    startX: 0,
    startY: 0,
    velocityX: 0,
    velocityY: 0,
    radius: 5,
  );

  AttackPatternDefinition pattern(String id) => AttackPatternDefinition(
    id: id,
    durationSeconds: 1,
    boxWidth: 100,
    boxHeight: 100,
    projectileDamage: 2,
    invulnerabilitySeconds: 0.5,
    projectiles: <DodgeProjectileSpawn>[projectile()],
  );

  EnemyDefinition enemy({
    int maxHp = 12,
    int spareThreshold = 100,
    int mercyGain = 50,
  }) => EnemyDefinition(
    id: 'test_enemy',
    name: 'Test Node',
    maxHp: maxHp,
    spareThreshold: spareThreshold,
    mercyGain: mercyGain,
    baseAttackDamage: 2,
    attackPatterns: <AttackPatternDefinition>[
      pattern('first'),
      pattern('second'),
    ],
  );

  CombatSkillDefinition skill({
    String id = 'pulse',
    int cost = 8,
    int damage = 8,
  }) => CombatSkillDefinition(
    id: id,
    name: 'Pulse',
    description: 'A test ability.',
    staminaCost: cost,
    damage: damage,
  );

  CombatState start({
    int playerHp = 20,
    int playerStamina = 20,
    int enemyHp = 12,
    int spareThreshold = 100,
    int mercyGain = 50,
  }) => engine.startEncounter(
    encounterId: 'test',
    enemy: enemy(
      maxHp: enemyHp,
      spareThreshold: spareThreshold,
      mercyGain: mercyGain,
    ),
    playerStats: PlayerCombatStats(
      hp: playerHp,
      maxHp: 20,
      stamina: playerStamina,
      maxStamina: 20,
    ),
        skills: <CombatSkillDefinition>[skill()],
    guardianRecruited: true,
  );

  test('basic fight damages the enemy and opens enemyDodge after both act', () {
    var next = engine.applyPlayerAction(start(), const BasicFightAction());
    expect(next.enemyStats.hp, 8);
    expect(next.phase, CombatPhase.playerTurn);
    expect(next.activePartyMember, CombatPartyMember.guardian);

    next = engine.applyPlayerAction(next, const BasicFightAction());
    expect(next.enemyStats.hp, 4);
    expect(next.phase, CombatPhase.enemyDodge);
    expect(next.activeAttackPattern?.id, 'first');
    expect(next.turnNumber, 1);
  });

    test('player actions throw outside playerTurn', () {
    var dodging = engine.applyPlayerAction(start(), const BasicFightAction());
    dodging = engine.applyPlayerAction(dodging, const BasicFightAction());

    expect(
      () => engine.applyPlayerAction(dodging, const BasicFightAction()),
      throwsStateError,
    );
  });

  test('skill deducts stamina and applies its damage', () {
    final next = engine.applyPlayerAction(start(), UseSkillAction('pulse'));

    expect(next.playerStats.stamina, 12);
    expect(next.enemyStats.hp, 4);
    expect(next.phase, CombatPhase.playerTurn);
    expect(next.activePartyMember, CombatPartyMember.guardian);
  });

  test('insufficient stamina leaves the player turn intact', () {
    final initial = start(playerStamina: 4);
    final next = engine.applyPlayerAction(initial, UseSkillAction('pulse'));

    expect(next.phase, CombatPhase.playerTurn);
    expect(next.playerStats.stamina, 4);
    expect(next.enemyStats, initial.enemyStats);
    expect(next.statusMessage, contains('Not enough Stamina'));
  });

  test('an item heals HP clamped to max and advances the party turn', () {
    final next = engine.applyPlayerAction(
      start(playerHp: 10),
      UseItemAction('herb', healAmount: 99),
    );

    expect(next.playerStats.hp, 20);
    expect(next.phase, CombatPhase.playerTurn);
    expect(next.activePartyMember, CombatPartyMember.guardian);
  });

  test('mercy fills Spare over the party and spares the enemy', () {
    var state = engine.applyPlayerAction(start(), const MercyAction());
    expect(state.phase, CombatPhase.playerTurn);
    expect(state.enemyStats.spare, 50);
    expect(state.activePartyMember, CombatPartyMember.guardian);

    state = engine.applyPlayerAction(state, const MercyAction());
    expect(state.phase, CombatPhase.spared);
    expect(state.enemyStats.spare, 100);
    expect(state.isTerminal, isTrue);
  });

  test('a final strike transitions directly to victory', () {
    final next = engine.applyPlayerAction(
      start(enemyHp: 4),
      const BasicFightAction(),
    );

    expect(next.enemyStats.hp, 0);
    expect(next.phase, CombatPhase.victory);
    expect(next.isTerminal, isTrue);
  });

  test('dodge hits deduct HP and can defeat the player', () {
    var state = engine.applyPlayerAction(
      start(playerHp: 2),
      const BasicFightAction(),
    );
    state = engine.applyPlayerAction(state, const BasicFightAction());
    state = engine.applyDodgeOutcome(state, hitsTaken: 1);

    expect(state.playerStats.hp, 0);
    expect(state.phase, CombatPhase.defeat);
    expect(state.isTerminal, isTrue);
  });

  test('dodge outcomes advance to the next player turn', () {
    var state = engine.applyPlayerAction(start(), const BasicFightAction());
    state = engine.applyPlayerAction(state, const BasicFightAction());
    state = engine.applyDodgeOutcome(state, hitsTaken: 0);

    expect(state.phase, CombatPhase.playerTurn);
    expect(state.turnNumber, 2);
    expect(state.activeAttackPattern, isNull);
    expect(state.activePartyMember, CombatPartyMember.protagonist);
  });

    test('attack patterns cycle deterministically by turn number', () {
    var state = engine.applyPlayerAction(start(enemyHp: 100), const BasicFightAction());
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.activeAttackPattern?.id, 'first');

    state = engine.applyDodgeOutcome(state, hitsTaken: 0);
    state = engine.applyPlayerAction(state, const BasicFightAction());
    state = engine.applyPlayerAction(state, const BasicFightAction());
    expect(state.activeAttackPattern?.id, 'second');
  });
}
