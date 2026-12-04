import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/game/collision/player_collision_resolver.dart';
import 'package:echoes_of_logic/game/components/turin_component.dart';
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

  testWidgets('Turin component is present and starts idle/down', (
    tester,
  ) async {
    final protagonistResources = (await tester.runAsync(
      loadProtagonistResources,
    ))!;
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final game = EchoesGame(
      eventBus: eventBus,
      worldDefinition: createDevelopmentWorldDefinition(),
      protagonistResources: protagonistResources,
      turinResources: turinResources,
    );

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(game.isLoaded, isTrue);
    final turins = game.world.children.whereType<TurinComponent>().toList();
    expect(turins, hasLength(1));
    expect(turins.single.currentAnimationKey, 'idle/down');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Turin collision body sits at his feet', (tester) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => Vector2(0, 0),
      readProtagonistFacing: () => CharacterFacing.down,
      collisionResolver: resolver,
      initialPosition: Vector2.zero(),
    );

    // Rendered size preserves the native 64x64 sprite.
    expect(turin.size, Vector2(64, 64));
    // Collision body is feet-based: bottom aligns with the sprite's bottom.
    expect(turin.collisionBody.width, 32);
    expect(turin.collisionBody.height, 12);
    expect(turin.collisionBody.center.dy, closeTo(turin.position.y + 26, 1e-9));
    expect(turin.collisionBody.bottom, closeTo(turin.position.y + 32, 1e-9));
  });

  testWidgets('Turin switches to walk and back to idle on movement', (
    tester,
  ) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final protagonistPosition = Vector2(0, 0);
    CharacterFacing protagonistFacing = CharacterFacing.down;
    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => protagonistPosition,
      readProtagonistFacing: () => protagonistFacing,
      collisionResolver: resolver,
    );

    // Initial snap -> idle/down.
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');

    // Move the protagonist far to the right so Turin must follow right.
    protagonistPosition.setValues(200, 0);
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'walk/right');

    // Change direction to up.
    protagonistPosition.setValues(200, -200);
    turin.update(0.016);
    // Either still moving right/up depending on dominant axis; accept walk/*.
    expect(turin.currentAnimationKey!.startsWith('walk/'), isTrue);

    // Stop: protagonist stays put, Turin settles -> eventually idle.
    protagonistPosition.setValues(turin.position.x, turin.position.y);
    for (var i = 0; i < 60; i++) {
      turin.update(0.016);
    }
    expect(turin.currentAnimationKey!.startsWith('idle/'), isTrue);
  });

  testWidgets('blocked movement keeps Turin idle', (tester) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final protagonistPosition = Vector2(0, 0);
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => protagonistPosition,
      readProtagonistFacing: () => CharacterFacing.down,
      collisionResolver: _ZeroResolver(),
    );

    // Initial snap -> idle/down.
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');

    // Move the protagonist far away; the blocked resolver must keep Turin idle.
    protagonistPosition.setValues(500, 0);
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');
  });

  testWidgets('stopping distance keeps Turin idle', (tester) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    // Protagonist one unit away so the trailing target sits inside the stop
    // distance of Turin's current position after the initial snap.
    final protagonistPosition = Vector2(0, 1);
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => protagonistPosition,
      readProtagonistFacing: () => CharacterFacing.down,
      collisionResolver: resolver,
    );

    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');
  });

  testWidgets('idle preserves last facing direction', (tester) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final protagonistPosition = Vector2(0, 0);
    CharacterFacing protagonistFacing = CharacterFacing.down;
    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => protagonistPosition,
      readProtagonistFacing: () => protagonistFacing,
      collisionResolver: resolver,
    );

    // Initialize Turin behind the protagonist.
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');

    // Move the protagonist right so Turin must follow right.
    protagonistFacing = CharacterFacing.right;
    protagonistPosition.setValues(200, 0);
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'walk/right');

    // Bring the trailing target onto Turin's position so he stops, preserving
    // his last facing (right).
    protagonistPosition.setValues(turin.position.x + 48, turin.position.y);
    for (var i = 0; i < 20; i++) {
      turin.update(0.016);
    }
    expect(turin.currentAnimationKey, 'idle/right');
  });

  testWidgets('tiny movement noise does not flicker walking', (tester) async {
    final turinResources = (await tester.runAsync(loadTurinResources))!;

    final protagonistPosition = Vector2(0, 0);
    final resolver = PlayerCollisionResolver(
      worldBounds: WorldBounds.centered(width: 1000, height: 1000),
      obstacles: const [],
    );
    final turin = TurinComponent(
      resources: turinResources,
      readProtagonistPosition: () => protagonistPosition,
      readProtagonistFacing: () => CharacterFacing.down,
      collisionResolver: resolver,
    );

    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');

    // A sub-epsilon nudge of the protagonist must not flip Turin into walk.
    protagonistPosition.setValues(1e-4, 0);
    turin.update(0.016);
    expect(turin.currentAnimationKey, 'idle/down');
  });

  testWidgets(
    'Turin keeps walking while protagonist stationary but still catching up',
    (tester) async {
      final turinResources = (await tester.runAsync(loadTurinResources))!;

      final protagonistPosition = Vector2(0, 0);
      final resolver = PlayerCollisionResolver(
        worldBounds: WorldBounds.centered(width: 1000, height: 1000),
        obstacles: const [],
      );
      final turin = TurinComponent(
        resources: turinResources,
        readProtagonistPosition: () => protagonistPosition,
        readProtagonistFacing: () => CharacterFacing.down,
        collisionResolver: resolver,
      );

      // Initialize Turin at the protagonist's trailing position.
      turin.update(0.016);
      expect(turin.currentAnimationKey, 'idle/down');

      // Protagonist jumps ahead and stays stationary; Turin must catch up -> walk.
      protagonistPosition.setValues(500, 0);
      turin.update(0.016);
      expect(turin.currentAnimationKey!.startsWith('walk/'), isTrue);
    },
  );
}
