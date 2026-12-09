import 'package:echoes_of_logic/features/exploration/domain/world_enemy_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_size.dart';
import 'package:echoes_of_logic/game/components/overworld_enemy_component.dart';
import 'package:echoes_of_logic/services/assets/enemy_art.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldEnemyPlacement bossPlacement() => WorldEnemyPlacement(
    id: 'village_2_far_left_boss',
    enemyId: 'pathmere_boss',
    position: const WorldPoint(x: 0, y: 0),
    hitboxSize: WorldSize(width: 56, height: 64),
    displayName: 'Axiom Warden',
  );

  testWidgets('OverworldEnemyComponent loads a valid boss sprite', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final game = FlameGame();
    final component = OverworldEnemyComponent(placement: bossPlacement());

    await tester.runAsync(() => sharedEnemyArt('pathmere_boss'));
    await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
    await game.world.add(component);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(component.art, isNotNull);
    expect(component.art!.sourceRect.width, 78);
    expect(component.art!.sourceRect.height, 75);
  });
}
