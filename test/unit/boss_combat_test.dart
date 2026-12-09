import 'package:echoes_of_logic/features/combat/domain/combat_action.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_engine.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_phase.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_state.dart';
import 'package:echoes_of_logic/features/combat/domain/encounter_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

void main() {
  const engine = CombatEngine();

  test('three ACTs fill the Warden Spare bar without ending the battle', () {
    var state = encounterForEnemyId('pathmere_boss')!;
    expect(state.enemyStats.spare, 0);

    for (final actId in <String>['analyze_axiom', 'stabilize_core', 'reason']) {
      // Give the turn back to the protagonist so the test isolates ACT.
      state = _asProtagonistTurn(state);
      state = engine.applyPlayerAction(state, ActAction(actId));
      if (state.phase == CombatPhase.enemyDodge) {
        state = engine.applyDodgeOutcome(state, hitsTaken: 0);
      }
    }

    expect(state.enemyStats.spare, 100);
    expect(state.phase, CombatPhase.playerTurn);
    expect(state.canSpare, isTrue);

    state = _asProtagonistTurn(state);
    state = engine.applyPlayerAction(state, const MercyAction());
    expect(state.phase, CombatPhase.spared);
  });

  testWidgets('Boss.png exposes five 78x75 pose frames', (tester) async {
    final art = (await tester.runAsync(loadBossArt))!;
    addTearDown(art.dispose);

    expect(art.frames, hasLength(5));
    for (final frame in art.frames) {
      expect(frame.width, 78);
      expect(frame.height, 75);
    }
    expect(art.sourceRect, art.frames.first);
  });
}

CombatState _asProtagonistTurn(CombatState state) {
  if (state.activePartyMember == CombatPartyMember.protagonist) {
    return state;
  }
  return state.copyWith(activePartyMember: CombatPartyMember.protagonist);
}
