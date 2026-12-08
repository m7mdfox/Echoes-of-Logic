import 'package:echoes_of_logic/ui/widgets/battle_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

/// Kept in its own file: real asset decoding needs `tester.runAsync`, which
/// must not share an isolate with the pending-loaders used by the pure stage
/// layout tests.
void main() {
  testWidgets('draws the authored battle idle and the Watercooler sprite', (
    tester,
  ) async {
    final resources = (await tester.runAsync(loadProtagonistResources))!;
    addTearDown(resources.dispose);
    final enemy = (await tester.runAsync(loadWatercoolerArt))!;
    addTearDown(enemy.dispose);

    final layout = BattleLayout.compute(
      size: const Size(844, 390),
      boxSize: const Size(240, 120),
    );

    Widget stage({required bool attacking}) => MaterialApp(
      home: Stack(
        children: <Widget>[
          BattleCombatants(
            layout: layout,
            protagonist: resources,
            enemy: enemy,
            attacking: attacking,
            enemyHp: 24,
            playerHp: 20,
          ),
        ],
      ),
    );

    await tester.pumpWidget(stage(attacking: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    // The battle rests in the authored `idle_battle` strip: six 36x38 frames.
    final idle = resolveBattleIdleAnimation(resources);
    expect(idle, isNotNull);
    expect(idle!.frames, hasLength(6));
    for (final frame in idle.frames) {
      expect(frame.sprite.srcSize.x, 36);
      expect(frame.sprite.srcSize.y, 38);
    }
    final strike = resources.bodyAnimation(kBattleAttackState);
    expect(strike, isNotNull);
    expect(strike!.frames, hasLength(8));

    // The two states are mutually exclusive: no battle frame can show the idle
    // and the strike together.
    expect(
      resolveVisibleBattleAnimation(
        idle: idle,
        attack: strike,
        attacking: false,
      ),
      same(idle),
    );
    expect(
      resolveVisibleBattleAnimation(
        idle: idle,
        attack: strike,
        attacking: true,
      ),
      same(strike),
    );
    expect(
      resolveVisibleBattleAnimation(idle: idle, attack: null, attacking: true),
      same(idle),
    );

    // The enemy is drawn from the Watercooler's own atlas frame.
    expect(enemy.sourceRect.width, 27);
    expect(enemy.sourceRect.height, 43);

    // The strike replaces the idle, and the idle returns afterwards.
    await tester.pumpWidget(stage(attacking: true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(stage(attacking: false));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
