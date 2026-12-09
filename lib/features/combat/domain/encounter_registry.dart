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
CombatState? encounterForEnemyId(
  String enemyId, {
  bool guardianRecruited = false,
}) => switch (enemyId.trim()) {
  'watercooler' => CombatEngine().startEncounter(
    encounterId: 'pathmere_watercooler',
    enemy: watercooler,
    playerStats: pathmerePlayerStats,
    guardianStats: pathmerePlayerStats,
    guardianRecruited: guardianRecruited,
    skills: pathmereSkills,
  ),
  'pathmere_boss' => CombatEngine().startEncounter(
    encounterId: 'pathmere_axiom_warden',
    enemy: pathmereBoss,
    playerStats: pathmerePlayerStats,
    guardianStats: pathmerePlayerStats,
    guardianRecruited: guardianRecruited,
    skills: pathmereSkills,
  ),
  _ => null,
};
