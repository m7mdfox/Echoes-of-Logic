import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/encounter_registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('encounterForEnemyId', () {
    test('resolves watercooler to a fresh, non-terminal encounter', () {
      final first = encounterForEnemyId('watercooler');
      final second = encounterForEnemyId('watercooler');

      expect(first, isNotNull);
      expect(second, isNotNull);
      expect(
        identical(first, second),
        isFalse,
        reason: 'every contact must start a clean battle',
      );

      final encounter = first!;
      expect(encounter.encounterId, 'pathmere_watercooler');
      expect(encounter.enemy.name, 'Watercooler');
      expect(encounter.enemy.id, 'watercooler');
      expect(encounter.phase, isNot(CombatPhase.victory));
      expect(encounter.phase, isNot(CombatPhase.spared));
      expect(encounter.phase, isNot(CombatPhase.defeat));
      expect(encounter.playerStats.hp, 20);
      expect(encounter.playerStats.maxHp, 20);
      expect(encounter.playerStats.stamina, 20);
      expect(encounter.playerStats.maxStamina, 20);
      expect(encounter.skills, hasLength(2));
      expect(
        encounter.skills.map((skill) => skill.id),
        contains('basic_strike'),
      );
      expect(
        encounter.skills.map((skill) => skill.id),
        contains('logic_pulse'),
      );
    });

    test('returns null for an unknown or blank id', () {
      expect(encounterForEnemyId('unknown_enemy'), isNull);
      expect(encounterForEnemyId(''), isNull);
      expect(encounterForEnemyId('   '), isNull);
    });
  });

  group('shared fixtures', () {
    test(
      'pathmerePlayerStats and pathmereSkills match the debug encounter',
      () {
        expect(pathmerePlayerStats.hp, 20);
        expect(pathmereSkills, hasLength(2));
        expect(debugWatercoolerEncounter.encounterId, 'debug_watercooler');
        expect(debugWatercoolerEncounter.enemy.id, 'watercooler');
        expect(debugWatercoolerEncounter.playerStats, pathmerePlayerStats);
        expect(
          debugWatercoolerEncounter.skills.map((skill) => skill.id).toList(),
          pathmereSkills.map((skill) => skill.id).toList(),
        );
      },
    );
  });

  group('CombatController.startEncounterById', () {
    test('sets state for a known id and reports success', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final controller = container.read(combatControllerProvider.notifier);
      expect(container.read(combatControllerProvider), isNull);

      final started = controller.startEncounterById('watercooler');

      expect(started, isTrue);
      expect(container.read(combatControllerProvider), isNotNull);
      expect(
        container.read(combatControllerProvider)?.encounterId,
        'pathmere_watercooler',
      );
    });

    test('leaves state untouched for an unknown id and reports failure', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final controller = container.read(combatControllerProvider.notifier);
      controller.startDebugEncounter();
      final before = container.read(combatControllerProvider);

      final started = controller.startEncounterById('missing_enemy');

      expect(started, isFalse);
      expect(container.read(combatControllerProvider), before);
    });
  });
}
