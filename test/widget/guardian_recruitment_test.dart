import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/game/components/guardian_component.dart';
import 'package:echoes_of_logic/game/components/turin_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('recruiting Guardian spawns it behind Turin and is idempotent', (
    tester,
  ) async {
    final protagonistResources = (await tester.runAsync(
      loadProtagonistResources,
    ))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final guardianResources = (await tester.runAsync(loadGuardianResources))!;

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: createDevelopmentWorldDefinition(),
      protagonistResources: protagonistResources,
      turinResources: turinResources,
      guardianResources: guardianResources,
    );

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(game.isLoaded, isTrue);
    expect(game.isGuardianRecruited, isFalse);
    expect(game.world.children.whereType<GuardianComponent>(), isEmpty);

    expect(game.recruitGuardian(), isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(game.isGuardianRecruited, isTrue);
    final guardians = game.world.children
        .whereType<GuardianComponent>()
        .toList();
    expect(guardians, hasLength(1));

    // Repeated recruitment is ignored.
    expect(game.recruitGuardian(), isFalse);
    expect(game.world.children.whereType<GuardianComponent>(), hasLength(1));

    final turins = game.world.children.whereType<TurinComponent>().toList();
    expect(turins, hasLength(1));

    // Guardian sits behind Turin (order: protagonist -> Turin -> Guardian).
    final guardian = guardians.single;
    final turin = turins.single;
    expect(guardian.position.y, lessThan(turin.position.y));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
