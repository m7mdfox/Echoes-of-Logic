import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_state.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/combatant_stats.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_effect.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts the debug encounter and advances through dodge', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(combatControllerProvider.notifier);
    container.read(guardianRecruitedProvider.notifier).setRecruited(true);

    controller.startDebugEncounter(
      guardianRecruited: container.read(guardianRecruitedProvider),
    );
    expect(
      container.read(combatControllerProvider)?.encounterId,
      'debug_watercooler',
    );
    expect(
      container.read(combatControllerProvider)?.phase,
      CombatPhase.playerTurn,
    );

    controller.performBasicFight();
    controller.performBasicFight();
    final dodging = container.read(combatControllerProvider)!;
    expect(dodging.phase, CombatPhase.enemyDodge);
    expect(dodging.enemyStats.hp, 16);

    controller.completeDodge(hitsTaken: 0);
    final nextTurn = container.read(combatControllerProvider)!;
    expect(nextTurn.phase, CombatPhase.playerTurn);
    expect(nextTurn.turnNumber, 2);

    controller.endEncounter();
    expect(container.read(combatControllerProvider), isNull);
  });

  test('performs skills and mercy through the controller', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(combatControllerProvider.notifier);
    container.read(guardianRecruitedProvider.notifier).setRecruited(true);
    controller.startDebugEncounter(
      guardianRecruited: container.read(guardianRecruitedProvider),
    );

    controller.performSkill('logic_pulse');
    var state = container.read(combatControllerProvider)!;
    expect(state.playerStats.stamina, 12);
    expect(state.enemyStats.hp, 16);
    expect(state.activePartyMember, CombatPartyMember.guardian);

    controller.performBasicFight();
    state = container.read(combatControllerProvider)!;
    expect(state.phase, CombatPhase.enemyDodge);

    controller.completeDodge(hitsTaken: 0);
    controller.performMercy();
    state = container.read(combatControllerProvider)!;
    expect(state.enemyStats.spare, 50);
    expect(state.activePartyMember, CombatPartyMember.guardian);

    controller.performMercy();
    state = container.read(combatControllerProvider)!;
    expect(state.phase, CombatPhase.spared);
  });

  test('performs an item by consuming it from inventory', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(combatControllerProvider.notifier);
    final inventory = container.read(inventoryControllerProvider.notifier);
    final herb = InventoryItem(
      id: 'herb',
      name: 'Healing Herb',
      description: 'Restores health.',
      effect: RestoreHealthEffect(amount: 5),
    );
    inventory.add(herb);

    container.read(guardianRecruitedProvider.notifier).setRecruited(true);

    controller.startEncounter(
      encounterId: 'item_test',
      enemy: watercooler,
      playerStats: PlayerCombatStats(
        hp: 10,
        maxHp: 20,
        stamina: 20,
        maxStamina: 20,
      ),
      skills: const <CombatSkillDefinition>[],
      guardianRecruited: container.read(guardianRecruitedProvider),
    );

    controller.performItem('herb');
    controller.performBasicFight();

    final state = container.read(combatControllerProvider)!;
    expect(state.playerStats.hp, 15);
    expect(state.phase, CombatPhase.enemyDodge);
    expect(container.read(inventoryControllerProvider).stacks, isEmpty);
  });
}
