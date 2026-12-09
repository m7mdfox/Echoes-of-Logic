import 'attack_pattern_definition.dart';
import 'combat_act_definition.dart';
import 'combat_engine.dart';
import 'combat_skill_definition.dart';
import 'combat_state.dart';
import 'combatant_stats.dart';
import 'enemy_definition.dart';

final CombatSkillDefinition pathmereBasicStrike = CombatSkillDefinition(
  id: 'basic_strike',
  name: 'Basic Strike',
  description: 'A direct strike with no Stamina cost.',
  staminaCost: 0,
  damage: CombatEngine.basicDamage,
);

final CombatSkillDefinition _logicPulse = CombatSkillDefinition(
  id: 'logic_pulse',
  name: 'Logic Pulse',
  description: 'A focused pulse of ordered logic. Costs 8 Stamina.',
  staminaCost: 8,
  damage: 8,
);

final AttackPatternDefinition _logicRain = AttackPatternDefinition(
  id: 'logic_rain',
  durationSeconds: 4,
  boxWidth: 240,
  boxHeight: 120,
  projectileDamage: 2,
  invulnerabilitySeconds: 0.8,
  projectiles: <DodgeProjectileSpawn>[
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.4,
      startX: -55,
      startY: -90,
      velocityX: 0,
      velocityY: 110,
      radius: 7,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.1,
      startX: 0,
      startY: -90,
      velocityX: 0,
      velocityY: 110,
      radius: 7,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.8,
      startX: 55,
      startY: -90,
      velocityX: 0,
      velocityY: 110,
      radius: 7,
    ),
  ],
);

final AttackPatternDefinition _crossCheck = AttackPatternDefinition(
  id: 'cross_check',
  durationSeconds: 4.5,
  boxWidth: 240,
  boxHeight: 120,
  projectileDamage: 2,
  invulnerabilitySeconds: 0.8,
  projectiles: <DodgeProjectileSpawn>[
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.5,
      startX: -150,
      startY: -25,
      velocityX: 115,
      velocityY: 0,
      radius: 7,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.3,
      startX: 150,
      startY: 25,
      velocityX: -115,
      velocityY: 0,
      radius: 7,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.1,
      startX: 0,
      startY: 95,
      velocityX: 0,
      velocityY: -105,
      radius: 7,
    ),
  ],
);

final AttackPatternDefinition _axiomSweep = AttackPatternDefinition(
  id: 'axiom_sweep',
  durationSeconds: 5.2,
  boxWidth: 260,
  boxHeight: 130,
  projectileDamage: 3,
  invulnerabilitySeconds: 0.85,
  projectiles: <DodgeProjectileSpawn>[
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: -130,
      startY: -85,
      velocityX: 0,
      velocityY: 95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: -95,
      startY: -85,
      velocityX: 0,
      velocityY: 95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: 95,
      startY: -85,
      velocityX: 0,
      velocityY: 95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: 130,
      startY: -85,
      velocityX: 0,
      velocityY: 95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.5,
      startX: -130,
      startY: 85,
      velocityX: 0,
      velocityY: -95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.5,
      startX: -95,
      startY: 85,
      velocityX: 0,
      velocityY: -95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.5,
      startX: 95,
      startY: 85,
      velocityX: 0,
      velocityY: -95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.5,
      startX: 130,
      startY: 85,
      velocityX: 0,
      velocityY: -95,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.8,
      startX: -120,
      startY: -85,
      velocityX: 0,
      velocityY: 90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.8,
      startX: -80,
      startY: -85,
      velocityX: 0,
      velocityY: 90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.8,
      startX: 80,
      startY: -85,
      velocityX: 0,
      velocityY: 90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.8,
      startX: 120,
      startY: -85,
      velocityX: 0,
      velocityY: 90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 4.0,
      startX: -65,
      startY: 85,
      velocityX: 0,
      velocityY: -90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 4.0,
      startX: -35,
      startY: 85,
      velocityX: 0,
      velocityY: -90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 4.0,
      startX: 35,
      startY: 85,
      velocityX: 0,
      velocityY: -90,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 4.0,
      startX: 65,
      startY: 85,
      velocityX: 0,
      velocityY: -90,
      radius: 8,
    ),
  ],
);

final AttackPatternDefinition _wardenConverge = AttackPatternDefinition(
  id: 'warden_converge',
  durationSeconds: 5.4,
  boxWidth: 260,
  boxHeight: 130,
  projectileDamage: 3,
  invulnerabilitySeconds: 0.85,
  projectiles: <DodgeProjectileSpawn>[
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: -140,
      startY: 0,
      velocityX: 70,
      velocityY: 0,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.3,
      startX: 140,
      startY: 0,
      velocityX: -70,
      velocityY: 0,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.8,
      startX: 0,
      startY: -75,
      velocityX: 0,
      velocityY: 55,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 0.8,
      startX: 0,
      startY: 75,
      velocityX: 0,
      velocityY: -55,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.6,
      startX: -130,
      startY: -65,
      velocityX: 55,
      velocityY: 27,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.6,
      startX: 130,
      startY: -65,
      velocityX: -55,
      velocityY: 27,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.6,
      startX: -130,
      startY: 65,
      velocityX: 55,
      velocityY: -27,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 1.6,
      startX: 130,
      startY: 65,
      velocityX: -55,
      velocityY: -27,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.9,
      startX: -140,
      startY: 20,
      velocityX: 72,
      velocityY: -8,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 2.9,
      startX: 140,
      startY: -20,
      velocityX: -72,
      velocityY: 8,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 3.7,
      startX: -20,
      startY: -75,
      velocityX: 4,
      velocityY: 58,
      radius: 8,
    ),
    DodgeProjectileSpawn(
      spawnTimeSeconds: 3.7,
      startX: 20,
      startY: 75,
      velocityX: -4,
      velocityY: -58,
      radius: 8,
    ),
  ],
);

final CombatActDefinition _analyzeAxiom = CombatActDefinition(
  id: 'analyze_axiom',
  label: 'Analyze Axiom',
  logLine: 'You trace the Warden\'s logic lattice. Its core is strained.',
  mercyGain: 35,
);

final CombatActDefinition _stabilizeCore = CombatActDefinition(
  id: 'stabilize_core',
  label: 'Stabilize Core',
  logLine: 'You steady the Warden\'s core. The static around it softens.',
  mercyGain: 35,
);

final CombatActDefinition _reason = CombatActDefinition(
  id: 'reason',
  label: 'Reason',
  logLine: 'You answer the Warden\'s proof with a simpler truth. It listens.',
  mercyGain: 35,
);

/// The Axiom Warden: the far-left Village 2 boss.
final EnemyDefinition pathmereBoss = EnemyDefinition(
  id: 'pathmere_boss',
  name: 'Axiom Warden',
  maxHp: 64,
  spareThreshold: 100,
  mercyGain: 35,
  baseAttackDamage: 3,
  attackPatterns: <AttackPatternDefinition>[_axiomSweep, _wardenConverge],
  acts: <CombatActDefinition>[_analyzeAxiom, _stabilizeCore, _reason],
);

/// The Watercooler: the enemy the Pathmere village plaza's hazard placement
/// resolves to. Combat numbers and attack patterns are unchanged from the
/// encounter this replaced; only the enemy's identity and presentation moved.
final EnemyDefinition watercooler = EnemyDefinition(
  id: 'watercooler',
  name: 'Watercooler',
  maxHp: 24,
  spareThreshold: 100,
  mercyGain: 50,
  baseAttackDamage: 2,
  attackPatterns: <AttackPatternDefinition>[_logicRain, _crossCheck],
);

/// Party statistics used by every Pathmere encounter in this slice.
///
/// Shared so the debug battle and authored overworld encounters start from the
/// same numbers instead of drifting apart.
final PlayerCombatStats pathmerePlayerStats = PlayerCombatStats(
  hp: 20,
  maxHp: 20,
  stamina: 20,
  maxStamina: 20,
);

/// Skills offered to the player in Pathmere encounters.
final List<CombatSkillDefinition> pathmereSkills =
    List<CombatSkillDefinition>.unmodifiable(<CombatSkillDefinition>[
      pathmereBasicStrike,
      _logicPulse,
    ]);

/// The deterministic encounter used by the debug battle route.
final CombatState debugWatercoolerEncounter = const CombatEngine()
    .startEncounter(
      encounterId: 'debug_watercooler',
      enemy: watercooler,
      playerStats: pathmerePlayerStats,
      skills: pathmereSkills,
    );
