import 'combat_skill_definition.dart';
import 'enemy_definition.dart';

/// Loads player abilities from authored content.
abstract interface class AbilityRepository {
  Future<List<CombatSkillDefinition>> loadAbilities();
}

/// Loads enemy definitions from authored content.
abstract interface class EnemyRepository {
  Future<List<EnemyDefinition>> loadEnemies();
}

/// Validated ability and enemy content for combat.
final class CombatContent {
  CombatContent({
    Iterable<CombatSkillDefinition> abilities = const <CombatSkillDefinition>[],
    Iterable<EnemyDefinition> enemies = const <EnemyDefinition>[],
  }) : abilities = List<CombatSkillDefinition>.unmodifiable(abilities),
       enemies = List<EnemyDefinition>.unmodifiable(enemies) {
    final skillIds = <String>{};
    for (final ability in this.abilities) {
      if (!skillIds.add(ability.id)) {
        throw ArgumentError.value(
          ability.id,
          'abilities',
          'must not contain duplicate ids',
        );
      }
    }
    final enemyIds = <String>{};
    for (final enemy in this.enemies) {
      if (!enemyIds.add(enemy.id)) {
        throw ArgumentError.value(
          enemy.id,
          'enemies',
          'must not contain duplicate ids',
        );
      }
    }
  }

  final List<CombatSkillDefinition> abilities;
  final List<EnemyDefinition> enemies;

  EnemyDefinition? enemyById(String enemyId) {
    final key = enemyId.trim();
    for (final enemy in enemies) {
      if (enemy.id == key) {
        return enemy;
      }
    }
    return null;
  }

  /// Authored abilities plus the always-available basic strike.
  List<CombatSkillDefinition> skillsWithBasicStrike(
    CombatSkillDefinition basicStrike,
  ) => List<CombatSkillDefinition>.unmodifiable(<CombatSkillDefinition>[
    basicStrike,
    ...abilities,
  ]);
}
