import 'dart:io';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/data/serialization/ability_json_codec.dart';
import 'package:echoes_of_logic/data/serialization/enemy_json_codec.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/enemy_definition.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const abilityCodec = AbilityJsonCodec();
  const enemyCodec = EnemyJsonCodec();

  final abilityFiles =
      Directory('assets/game_data/abilities')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final enemyFiles =
      Directory('assets/game_data/enemies')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('every ability JSON document decodes', () {
    final abilities = <CombatSkillDefinition>[
      for (final file in abilityFiles)
        abilityCodec.decode(file.readAsStringSync()),
    ];
    final byId = <String, CombatSkillDefinition>{
      for (final ability in abilities) ability.id: ability,
    };

    expect(abilityFiles, hasLength(3));
    expect(
      byId.keys,
      containsAll(<String>['logic_pulse', 'axiom_dampen', 'sleep_vector']),
    );

    final pulse = byId['logic_pulse']!;
    expect(pulse.name, 'Logic Pulse');
    expect(pulse.staminaCost, 8);
    expect(pulse.damage, 8);
    expect(pulse.description, 'Focused algorithmic strike.');
    expect(pulse.inflictStatusEffectId, isNull);

    final dampen = byId['axiom_dampen']!;
    expect(dampen.name, 'Axiom Dampen');
    expect(dampen.staminaCost, 6);
    expect(dampen.damage, 3);
    expect(dampen.inflictStatusEffectId, 'weakness');
    expect(dampen.inflictDurationTurns, 2);
    expect(dampen.description, 'Weakens enemy attack power for 2 turns.');

    final sleep = byId['sleep_vector']!;
    expect(sleep.name, 'Sleep Vector');
    expect(sleep.staminaCost, 10);
    expect(sleep.damage, 0);
    expect(sleep.inflictStatusEffectId, 'sleep');
    expect(sleep.inflictDurationTurns, 2);
    expect(sleep.description, 'Puts target into a 2-turn logic sleep.');
  });

  test('every enemy JSON document decodes', () {
    final enemies = <EnemyDefinition>[
      for (final file in enemyFiles) enemyCodec.decode(file.readAsStringSync()),
    ];
    final byId = <String, EnemyDefinition>{
      for (final enemy in enemies) enemy.id: enemy,
    };

    expect(enemyFiles, hasLength(2));
    expect(byId.keys, containsAll(<String>['watercooler', 'pathmere_boss']));
  });

  test('JSON enemies exactly match the synchronous fixtures', () {
    final watercoolerJson = enemyCodec.decode(
      File('assets/game_data/enemies/watercooler.json').readAsStringSync(),
    );
    final bossJson = enemyCodec.decode(
      File('assets/game_data/enemies/pathmere_boss.json').readAsStringSync(),
    );

    expect(watercoolerJson, watercooler);
    expect(bossJson, pathmereBoss);
    expect(bossJson.acts.map((act) => act.label), <String>[
      'Analyze Axiom',
      'Stabilize Core',
      'Reason',
    ]);
  });

  test('CombatController starts an encounter from JSON definitions', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final boss = enemyCodec.decode(
      File('assets/game_data/enemies/pathmere_boss.json').readAsStringSync(),
    );
    final abilities = <CombatSkillDefinition>[
      for (final file in abilityFiles)
        abilityCodec.decode(file.readAsStringSync()),
    ];

    final controller = container.read(combatControllerProvider.notifier);
    final started = controller.startEncounterById(
      'pathmere_boss',
      enemy: boss,
      skills: abilities,
    );

    expect(started, isTrue);
    final state = container.read(combatControllerProvider)!;
    expect(state.encounterId, 'pathmere_axiom_warden');
    expect(state.enemy.name, 'Axiom Warden');
    expect(state.enemyStats.hp, 64);
    expect(state.skills, hasLength(3));
    expect(
      state.skills.map((skill) => skill.id),
      containsAll(<String>['logic_pulse', 'axiom_dampen', 'sleep_vector']),
    );
  });
}
