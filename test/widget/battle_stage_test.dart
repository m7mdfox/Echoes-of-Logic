import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/dodge_simulation.dart';
import 'package:echoes_of_logic/game/combat/dodge_arena_game.dart';
import 'package:echoes_of_logic/game/combat/dodge_box_component.dart';
import 'package:echoes_of_logic/game/combat/soul_component.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:echoes_of_logic/ui/widgets/battle_visuals.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/battle_test_support.dart';

const List<String> _commandKeys = <String>[
  'battle-fight-button',
  'battle-skill-button',
  'battle-items-button',
  'battle-mercy-button',
];

Future<ProviderContainer> _pumpBattleAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      battleSoundtrackProvider.overrideWithValue(
        BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
      ),
      battleSequenceLoaderProvider.overrideWithValue(
        PendingBattleSequenceLoader(),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        PendingCharacterAnimationResourcesLoader(),
      ),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: BattleScreen()),
    ),
  );
  await tester.pump();
  await tester.pump();
  return container;
}

void main() {
  for (final size in <Size>[
    const Size(844, 390),
    const Size(960, 440),
    const Size(1280, 800),
    const Size(1920, 1080),
  ]) {
    testWidgets('fills the whole landscape viewport at $size', (tester) async {
      await _pumpBattleAt(tester, size);

      expect(tester.takeException(), isNull);

      // The animated background covers the entire screen: no letterboxed stage.
      final background = tester.getSize(find.byType(BattleGridBackground));
      expect(background.width, closeTo(size.width, 0.5));
      expect(background.height, closeTo(size.height, 0.5));

      for (final key in _commandKeys) {
        final rect = tester.getRect(find.byKey(Key(key)));
        expect(
          rect.width,
          greaterThanOrEqualTo(44),
          reason: '$key must remain a usable touch target at $size',
        );
        expect(rect.height, greaterThanOrEqualTo(44));
        expect(rect.left, greaterThanOrEqualTo(-0.5));
        expect(rect.right, lessThanOrEqualTo(size.width + 0.5));
        expect(rect.bottom, lessThanOrEqualTo(size.height + 0.5));
      }

      // The command row spans the interface instead of huddling in the centre.
      final first = tester.getRect(
        find.byKey(const Key('battle-fight-button')),
      );
      final last = tester.getRect(find.byKey(const Key('battle-mercy-button')));
      expect(last.right - first.left, greaterThan(size.width * 0.6));

      expect(
        tester.getRect(find.byKey(const Key('battle-status'))).bottom,
        lessThanOrEqualTo(size.height + 0.5),
      );
    });
  }

  testWidgets('portrait orientation renders without crashing', (tester) async {
    await _pumpBattleAt(tester, const Size(390, 844));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('battle-fight-button')), findsOneWidget);
  });

  testWidgets('layout keeps the box undistorted and the combatants apart', (
    tester,
  ) async {
    const size = Size(844, 390);
    final layout = BattleLayout.compute(
      size: size,
      boxSize: const Size(240, 120),
    );

    expect(layout.arena.width / layout.arena.height, closeTo(240 / 120, 1e-9));
    expect(layout.arena.width, greaterThan(size.width * 0.3));
    expect(layout.field.width, greaterThan(size.width * 0.9));
    expect(layout.protagonistAnchor.dx, lessThan(layout.arena.left));
    expect(layout.guardianAnchor.dx, greaterThan(layout.protagonistAnchor.dx));
    expect(layout.guardianAnchor.dx, lessThan(layout.arena.left));
    expect(layout.protagonistAnchor.dy, closeTo(layout.guardianAnchor.dy, 0.5));
    expect(layout.enemyCenter.dx, greaterThan(layout.arena.right));
    expect(layout.enemyMaxWidth, greaterThan(0));
    expect(layout.arena.bottom, lessThanOrEqualTo(layout.field.bottom + 0.5));
  });

  testWidgets('the dodge arena maps its box onto the layout rect', (
    tester,
  ) async {
    final container = await _pumpBattleAt(tester, const Size(844, 390));

    await tester.tap(find.byKey(const Key('battle-fight-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(tester.takeException(), isNull);

    final pattern = container
        .read(combatControllerProvider)!
        .activeAttackPattern!;
    final layout = BattleLayout.compute(
      size: const Size(844, 390),
      boxSize: Size(pattern.boxWidth, pattern.boxHeight),
    );

    final widget = tester.widget<GameWidget<DodgeArenaGame>>(
      find.byType(GameWidget<DodgeArenaGame>),
    );
    final game = widget.game!;

    // The arena fills the screen; the camera places the collision box exactly
    // where the layout draws it. Visual box and collision box cannot disagree.
    expect(
      tester.getSize(find.byType(GameWidget<DodgeArenaGame>)).width,
      closeTo(844, 0.5),
    );
    expect(game.viewZoom, closeTo(layout.arenaZoom, 1e-9));
    expect(game.arenaCenter.dx, closeTo(layout.arena.center.dx, 1e-9));
    expect(game.arenaCenter.dy, closeTo(layout.arena.center.dy, 1e-9));

    // The movement pad has its own region and never covers the box.
    final pad = tester.getRect(find.byKey(const Key('battle-move-pad')));
    expect(pad.overlaps(layout.arena), isFalse);
    expect(pad.bottom, greaterThan(layout.arena.bottom));
  });

  testWidgets('shows only the protagonist on the player side', (tester) async {
    await _pumpBattleAt(tester, const Size(844, 390));

    expect(find.byType(BattleCombatants), findsOneWidget);
    expect(find.text('PROTAGONIST'), findsOneWidget);
    expect(find.textContaining('TURIN'), findsNothing);
    expect(find.textContaining('Turin'), findsNothing);
  });

  testWidgets('the dodge box is the collision box, centred on the arena', (
    tester,
  ) async {
    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final simulation = DodgeSimulation(
      boxWidth: 240,
      boxHeight: 120,
      durationSeconds: 4,
      invulnerabilitySeconds: 0.8,
      projectiles: <DodgeProjectileSpawn>[
        DodgeProjectileSpawn(
          spawnTimeSeconds: 0,
          startX: 0,
          startY: -80,
          velocityX: 0,
          velocityY: 100,
          radius: 7,
        ),
      ],
    );
    final game = DodgeArenaGame(simulation: simulation, eventBus: eventBus);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<DodgeArenaGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final box = game.world.children.whereType<DodgeBoxComponent>().single;
    expect(box.size, Vector2(240, 120));
    expect(box.position, Vector2(-120, -60));
    expect(box.size.x, simulation.boxWidth);
    expect(box.size.y, simulation.boxHeight);

    // The soul is clamped to the visible frame, not to a larger rectangle.
    final soul = game.world.children.whereType<SoulComponent>().single;
    expect(soul.radius, simulation.soulRadius);
    simulation.step(10, inputX: 1, inputY: 0);
    expect(simulation.soulX, closeTo(simulation.boxWidth / 2 - 7, 1e-9));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
