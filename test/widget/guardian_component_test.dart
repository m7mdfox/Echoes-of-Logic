import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/game/collision/player_collision_resolver.dart';
import 'package:echoes_of_logic/game/components/guardian_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/world/world_bounds.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _ZeroResolver extends PlayerCollisionResolver {
  _ZeroResolver()
    : super(
        worldBounds: WorldBounds.centered(width: 1000, height: 1000),
        obstacles: const [],
      );

  @override
  Vector2 resolve({required Rect body, required Vector2 delta}) =>
      Vector2.zero();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Guardian component starts idle/down after recruitment', (
    tester,
  ) async {
    final guardianResources = (await tester.runAsync(loadGuardianResources))!;

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );

    final leaderPosition = Vector2.zero();
    final leaderFacing = CharacterFacing.down;
    final guardian = GuardianComponent(
      resources: guardianResources,
      readProtagonistPosition: () => leaderPosition,
      readProtagonistFacing: () => leaderFacing,
      collisionResolver: resolver,
      initialPosition: Vector2(0, 48),
    );

    guardian.update(0.016);
    expect(guardian.currentAnimationKey, 'idle/down');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Guardian follows leader and keeps spacing', (tester) async {
    final guardianResources = (await tester.runAsync(loadGuardianResources))!;

    final leaderPosition = Vector2(0, 0);
    CharacterFacing leaderFacing = CharacterFacing.down;
    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    final guardian = GuardianComponent(
      resources: guardianResources,
      readProtagonistPosition: () => leaderPosition,
      readProtagonistFacing: () => leaderFacing,
      collisionResolver: resolver,
    );

    guardian.update(0.016);
    expect(guardian.currentAnimationKey, 'idle/down');

    // Leader moves far away; guardian must follow.
    leaderPosition.setValues(200, 0);
    leaderFacing = CharacterFacing.right;
    guardian.update(0.016);
    expect(guardian.currentAnimationKey!.startsWith('walk/'), isTrue);

    // Blocked resolver keeps guardian idle.
    final blockedGuardian = GuardianComponent(
      resources: guardianResources,
      readProtagonistPosition: () => leaderPosition,
      readProtagonistFacing: () => leaderFacing,
      collisionResolver: _ZeroResolver(),
    );
    blockedGuardian.update(0.016);
    expect(blockedGuardian.currentAnimationKey, 'idle/down');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
