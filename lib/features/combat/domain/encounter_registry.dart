import 'combat_engine.dart';
import 'combat_fixtures.dart';
import 'combat_state.dart';

/// Resolves authored overworld `enemyId` values to encounter content.
///
/// The registry is the single place that knows which fixture an overworld enemy
/// starts, so the engine and the screens never build combat state themselves
/// and no JSON enemy codec is needed for this slice. A fresh state is produced
/// per call so every contact begins a clean battle.
///
/// Returns `null` for an unknown id, which callers treat as "no encounter".
CombatState? encounterForEnemyId(String enemyId) => switch (enemyId.trim()) {
  'corrupted_node' => const CombatEngine().startEncounter(
    encounterId: 'pathmere_corrupted_node',
    enemy: corruptedNode,
    playerStats: pathmerePlayerStats,
    skills: pathmereSkills,
  ),
  _ => null,
};
