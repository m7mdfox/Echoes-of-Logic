import 'dart:ui';

import 'package:echoes_of_logic/game/collision/player_collision_resolver.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/movement/player_movement.dart';
import 'package:echoes_of_logic/game/world/world_bounds.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Rect bodyAt(double centerX, double centerY) =>
      Rect.fromCenter(center: Offset(centerX, centerY), width: 20, height: 20);

  // Mirrors PlayerComponent.collisionBody for the default 18 x 12 feet body
  // with its (0, 15) offset from the visual center. [position] is Flame's
  // Float32-backed Vector2, so this is the exact component reconstruction path.
  Rect playerBodyAt(Vector2 position) => Rect.fromCenter(
    center: Offset(position.x, position.y + 15),
    width: 18,
    height: 12,
  );

  final squareWorld = WorldBounds.centered(width: 200, height: 200);
  const obstacle = Rect.fromLTWH(-20, -20, 40, 40);

  // Obstacle contact is intentionally snapped outside by a scale-aware
  // Float32 clearance. Displacement expectations only need to accommodate that
  // sub-pixel gap; penetration assertions below are exact.
  const contactSlack = 1e-3;

  PlayerCollisionResolver resolverWith({
    WorldBounds? worldBounds,
    List<Rect> obstacles = const <Rect>[],
  }) {
    return PlayerCollisionResolver(
      worldBounds: worldBounds ?? squareWorld,
      obstacles: obstacles,
    );
  }

  group('PlayerCollisionResolver movement', () {
    test('moves freely when no obstacle or boundary is hit', () {
      final resolver = resolverWith();

      final result = resolver.resolve(
        body: bodyAt(0, 0),
        delta: Vector2(30, -20),
      );

      expect(result.x, closeTo(30, 1e-6));
      expect(result.y, closeTo(-20, 1e-6));
    });

    test('returns zero for zero movement', () {
      final resolver = resolverWith();

      final result = resolver.resolve(
        body: bodyAt(0, 0),
        delta: Vector2.zero(),
      );

      expect(result, Vector2.zero());
    });
  });

  group('PlayerCollisionResolver world boundaries', () {
    test('stops at the right boundary', () {
      final result = resolverWith().resolve(
        body: bodyAt(80, 0),
        delta: Vector2(50, 0),
      );

      expect(result.x, closeTo(10, 1e-6));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('stops at the left boundary', () {
      final result = resolverWith().resolve(
        body: bodyAt(-80, 0),
        delta: Vector2(-50, 0),
      );

      expect(result.x, closeTo(-10, 1e-6));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('stops at the bottom boundary', () {
      final result = resolverWith().resolve(
        body: bodyAt(0, 80),
        delta: Vector2(0, 50),
      );

      expect(result.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(10, 1e-6));
    });

    test('stops at the top boundary', () {
      final result = resolverWith().resolve(
        body: bodyAt(0, -80),
        delta: Vector2(0, -50),
      );

      expect(result.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(-10, 1e-6));
    });
  });

  group('PlayerCollisionResolver obstacle collision', () {
    test('stops against an obstacle from the left', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(-50, 0), delta: Vector2(100, 0));

      expect(result.x, closeTo(20, contactSlack));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('stops against an obstacle from the right', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(50, 0), delta: Vector2(-100, 0));

      expect(result.x, closeTo(-20, contactSlack));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('stops against an obstacle from above', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(0, -50), delta: Vector2(0, 100));

      expect(result.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(20, contactSlack));
    });

    test('stops against an obstacle from below', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(0, 50), delta: Vector2(0, -100));

      expect(result.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(-20, contactSlack));
    });

    test(
      'blocks one axis while sliding on the other when moving diagonally',
      () {
        final result = resolverWith(
          obstacles: <Rect>[obstacle],
        ).resolve(body: bodyAt(-50, 0), delta: Vector2(40, 10));

        expect(result.x, closeTo(20, contactSlack));
        expect(result.y, closeTo(10, 1e-6));
      },
    );

    test('slides along the top edge of an obstacle', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(-50, -30), delta: Vector2(100, 0));

      expect(result.x, closeTo(100, 1e-4));
      expect(result.y, closeTo(0, 1e-6));
    });

    test('slides along the left edge of an obstacle', () {
      final result = resolverWith(
        obstacles: <Rect>[obstacle],
      ).resolve(body: bodyAt(-30, 0), delta: Vector2(10, 10));

      expect(result.x, closeTo(0, 1e-6));
      expect(result.y, closeTo(10, 1e-6));
    });

    test('stops at an obstacle corner without penetrating it', () {
      final resolver = resolverWith(obstacles: <Rect>[obstacle]);
      final start = bodyAt(-50, -50);

      // A slightly overshooting diagonal reaches the top face while the other
      // axis is free to slide past the corner. The vertical stop is the
      // documented outward clearance, not exact flush contact.
      final result = resolver.resolve(body: start, delta: Vector2(21, 21));
      final moved = start.translate(result.x, result.y);

      expect(result.x, closeTo(21, 1e-6));
      expect(result.y, closeTo(20, contactSlack));
      expect(result.y, lessThan(20));
      expect(moved.bottom, lessThan(obstacle.top));
      expect(moved.overlaps(obstacle), isFalse);
    });

    test('uses the nearest of multiple obstacles deterministically', () {
      const first = Rect.fromLTWH(-50, -20, 20, 40);
      const second = Rect.fromLTWH(10, -20, 20, 40);
      final resolver = resolverWith(obstacles: <Rect>[first, second]);

      final result = resolver.resolve(
        body: bodyAt(-100, 0),
        delta: Vector2(200, 0),
      );

      expect(result.x, closeTo(40, contactSlack));
      expect(result.y, closeTo(0, 1e-6));
    });
  });

  group('PlayerCollisionResolver numerical robustness', () {
    test(
      'stops at the obstacle edge during fractional multi-substep movement',
      () {
        final world = WorldBounds.centered(width: 1200, height: 900);
        const obstacle = Rect.fromLTWH(180, 120, 90, 150);
        final resolver = PlayerCollisionResolver(
          worldBounds: world,
          obstacles: <Rect>[obstacle],
        );
        final body = Rect.fromLTRB(
          109.61766136850804,
          176.2934593991397,
          127.61766136850804,
          188.2934593991397,
        );
        final delta = Vector2(76.75390570307215, -22.557436896152645);

        final result = resolver.resolve(body: body, delta: delta);
        final moved = body.translate(result.x, result.y);

        // Vector2 stores single-precision components. The pre-correction
        // displacement rounded to 52.38233947753906 and left this exact
        // double-precision body 8.46e-7 inside the obstacle. The returned
        // displacement now stops outside the edge, so strict non-penetration
        // holds without relying on an epsilon.
        expect(result.x, closeTo(52.38233863149196, contactSlack));
        expect(result.x, lessThan(52.38233947753906));
        expect(result.y, closeTo(delta.y, contactSlack));
        expect(moved.right, lessThanOrEqualTo(obstacle.left));
        expect(moved.right, lessThan(obstacle.left));
        expect(obstacle.left - moved.right, lessThan(contactSlack));
        expect(moved.left, lessThan(obstacle.left));
      },
    );

    test('reviewed scenario stays blocked across repeated Float32 updates', () {
      final world = WorldBounds.centered(width: 1200, height: 900);
      const obstacle = Rect.fromLTWH(180, 120, 90, 150);
      final resolver = PlayerCollisionResolver(
        worldBounds: world,
        obstacles: <Rect>[obstacle],
      );

      // Same starting geometry as the reviewed fractional scenario, but the
      // position is stored exactly as PlayerComponent stores it: in a
      // Float32-backed Vector2, with the body reconstructed from that value.
      final position = Vector2(118.61766136850804, 167.2934593991397);
      var body = playerBodyAt(position);
      expect(body.right, lessThan(obstacle.left));

      for (var frame = 0; frame < 120; frame++) {
        final result = resolver.resolve(
          body: body,
          delta: Vector2(76.75390570307215, 0),
        );
        position.add(result);
        body = playerBodyAt(position);

        expect(
          body.right,
          lessThanOrEqualTo(obstacle.left),
          reason: 'frame $frame penetrated the obstacle: $body',
        );
        expect(body.overlaps(obstacle), isFalse);
      }

      expect(obstacle.left - body.right, greaterThan(0));
      expect(obstacle.left - body.right, lessThan(contactSlack));
    });

    test('fractional obstacle edge blocks across repeated Float32 updates', () {
      final world = WorldBounds.centered(width: 1200, height: 900);
      const obstacle = Rect.fromLTWH(180.1, 120, 90, 150);
      final resolver = PlayerCollisionResolver(
        worldBounds: world,
        obstacles: <Rect>[obstacle],
      );

      final position = Vector2(118.61766136850804, 167.2934593991397);
      var body = playerBodyAt(position);

      for (var frame = 0; frame < 120; frame++) {
        final result = resolver.resolve(
          body: body,
          delta: Vector2(76.75390570307215, 0),
        );
        position.add(result);
        body = playerBodyAt(position);

        // The pre-correction resolver left this body 6.1e-6 inside the
        // fractional edge after the first update. The exact comparison below
        // fails for any positive overlap.
        expect(
          body.right,
          lessThanOrEqualTo(obstacle.left),
          reason: 'frame $frame penetrated the obstacle: $body',
        );
        expect(body.overlaps(obstacle), isFalse);
      }

      expect(body.right, lessThan(obstacle.left));
      expect(obstacle.left - body.right, lessThan(contactSlack));
    });

    test('free step short of a fractional edge cannot round inside', () {
      final world = WorldBounds.centered(width: 1200, height: 900);
      const obstacle = Rect.fromLTWH(180.1, 120, 90, 150);
      final resolver = PlayerCollisionResolver(
        worldBounds: world,
        obstacles: <Rect>[obstacle],
      );

      // One 16.25 ms frame at full speed. Its double-precision target is
      // 180.09999990463257, only 9.5e-8 short of the edge, so the pre-
      // correction crossing check did not snap and the stored Float32 position
      // rounded 6.1e-6 inside the obstacle. The following frames then moved
      // through it. The clearance-aware threshold snaps this target outside.
      final position = Vector2(168.5, 167.2934593991397);
      final delta = Vector2(160 * 0.01625, 0);
      var body = playerBodyAt(position);
      expect(body.overlaps(obstacle), isFalse);

      final first = resolver.resolve(body: body, delta: delta);
      position.add(first);
      body = playerBodyAt(position);

      expect(body.right, lessThanOrEqualTo(obstacle.left));
      expect(body.right, lessThan(obstacle.left));
      expect(body.overlaps(obstacle), isFalse);

      for (var frame = 0; frame < 120; frame++) {
        final result = resolver.resolve(body: body, delta: delta);
        position.add(result);
        body = playerBodyAt(position);

        expect(
          body.right,
          lessThanOrEqualTo(obstacle.left),
          reason: 'frame $frame penetrated the obstacle: $body',
        );
        expect(body.overlaps(obstacle), isFalse);
      }

      expect(obstacle.left - body.right, greaterThan(0));
      expect(obstacle.left - body.right, lessThan(contactSlack));
    });

    test('keeps flush contact across repeated substeps', () {
      const obstacle = Rect.fromLTWH(40, -50, 40, 100);
      final resolver = resolverWith(obstacles: <Rect>[obstacle]);
      var body = Rect.fromLTWH(22, -10, 18, 20);

      for (var frame = 0; frame < 20; frame++) {
        final result = resolver.resolve(body: body, delta: Vector2(30, 0));
        body = body.translate(result.x, result.y);

        expect(result.x, 0);
        expect(body.right, closeTo(obstacle.left, 1e-9));
        expect(body.overlaps(obstacle), isFalse);
      }
    });

    test('handles large negative movement to the left and up', () {
      final world = WorldBounds.centered(width: 1200, height: 900);
      const leftObstacle = Rect.fromLTWH(-100, -100, 60, 40);
      const aboveObstacle = Rect.fromLTWH(-100, -200, 40, 60);

      final fromRight = Rect.fromLTWH(40, -80, 18, 12);
      final leftResult = resolverWith(
        worldBounds: world,
        obstacles: <Rect>[leftObstacle],
      ).resolve(body: fromRight, delta: Vector2(-400, 0));
      final movedLeft = fromRight.translate(leftResult.x, leftResult.y);

      expect(leftResult.x, closeTo(-80, contactSlack));
      expect(movedLeft.left, greaterThanOrEqualTo(leftObstacle.right));
      expect(movedLeft.left, greaterThan(leftObstacle.right));
      expect(movedLeft.overlaps(leftObstacle), isFalse);

      final fromBelow = Rect.fromLTWH(-80, 80, 18, 12);
      final upResult = resolverWith(
        worldBounds: world,
        obstacles: <Rect>[aboveObstacle],
      ).resolve(body: fromBelow, delta: Vector2(0, -400));
      final movedUp = fromBelow.translate(upResult.x, upResult.y);

      expect(upResult.y, closeTo(-220, contactSlack));
      expect(movedUp.top, greaterThanOrEqualTo(aboveObstacle.bottom));
      expect(movedUp.top, greaterThan(aboveObstacle.bottom));
      expect(movedUp.overlaps(aboveObstacle), isFalse);
    });

    test('never penetrates an obstacle across representative movements', () {
      const obstacle = Rect.fromLTWH(-20, -20, 40, 40);
      const starts = <Rect>[
        Rect.fromLTWH(-50, -10, 20, 20),
        Rect.fromLTWH(30, -10, 20, 20),
        Rect.fromLTWH(-10, -50, 20, 20),
        Rect.fromLTWH(-10, 30, 20, 20),
      ];
      final deltas = <Vector2>[
        Vector2(100, 0),
        Vector2(-100, 0),
        Vector2(0, 100),
        Vector2(0, -100),
        Vector2(80, 80),
        Vector2(-80, -80),
        Vector2(80, -80),
        Vector2(-80, 80),
      ];
      final resolver = resolverWith(obstacles: <Rect>[obstacle]);

      for (final start in starts) {
        for (final delta in deltas) {
          final result = resolver.resolve(body: start, delta: delta);
          final moved = start.translate(result.x, result.y);

          expect(
            moved.overlaps(obstacle),
            isFalse,
            reason: 'start=$start delta=$delta moved=$moved',
          );
        }
      }
    });
  });

  group('PlayerCollisionResolver diagonal corner robustness', () {
    PlayerComponent createPlayer({
      required List<Rect> obstacles,
      required Vector2 startPosition,
      required Vector2 Function() readInput,
    }) {
      return PlayerComponent(
        movement: const PlayerMovement(),
        readInput: readInput,
        collisionResolver: PlayerCollisionResolver(
          worldBounds: WorldBounds.centered(width: 1200, height: 900),
          obstacles: obstacles,
        ),
        position: startPosition,
      );
    }

    test('exact reported diagonal step stays outside fractional corner', () {
      const obstacle = Rect.fromLTWH(180.1, 120, 90, 150);
      final delta = Vector2(1.0999999046325684, 4.0);
      final input = Vector2(
        delta.x / PlayerMovement.defaultSpeed,
        delta.y / 160,
      );
      final player = createPlayer(
        obstacles: const <Rect>[obstacle],
        startPosition: Vector2(170.0, 98.0),
        readInput: () => input,
      );

      expect(player.collisionBody, const Rect.fromLTRB(161, 107, 179, 119));
      expect(const PlayerMovement().deltaFor(input, 1), delta);

      player.update(1);

      expect(player.collisionBody.overlaps(obstacle), isFalse);
      expect(player.collisionBody.bottom, lessThan(obstacle.top));

      // Repeat the diagonal step across the top of the obstacle, then push
      // straight down while still over it; it must stay strictly outside.
      for (var frame = 0; frame < 20; frame++) {
        player.update(1);
        expect(
          player.collisionBody.overlaps(obstacle),
          isFalse,
          reason: 'frame $frame penetrated obstacle: ${player.collisionBody}',
        );
      }

      input.setValues(0, 4.0 / PlayerMovement.defaultSpeed);
      for (var frame = 0; frame < 120; frame++) {
        player.update(1);
        expect(player.collisionBody.overlaps(obstacle), isFalse);
        expect(player.collisionBody.bottom, lessThan(obstacle.top));
      }
    });

    test(
      'mirrored diagonal corner approaches stay outside across Float32 updates',
      () {
        const fractionalObstacle = Rect.fromLTWH(180.1, 120.1, 90.2, 150.2);
        final scenarios = <({String name, Vector2 start, Vector2 delta})>[
          (
            name: 'top-right single-substep',
            start: Vector2(280.0, 98.0),
            delta: Vector2(-0.6999999, 4.0),
          ),
          (
            name: 'bottom-left single-substep',
            start: Vector2(170.0, 263.0),
            delta: Vector2(1.0999999046325684, -4.0),
          ),
          (
            name: 'bottom-right single-substep',
            start: Vector2(280.0, 263.0),
            delta: Vector2(-0.6999999, -4.0),
          ),
          (
            name: 'bottom-left multi-substep Y-first into clearance',
            start: Vector2(166.0, 263.0),
            delta: Vector2(10.0, -3.3999998),
          ),
          (
            name: 'top-right multi-substep X-first into clearance',
            start: Vector2(276.0, 98.0),
            delta: Vector2(-3.3999998, 10.0),
          ),
        ];

        for (final scenario in scenarios) {
          final input = Vector2(
            scenario.delta.x / PlayerMovement.defaultSpeed,
            scenario.delta.y / PlayerMovement.defaultSpeed,
          );
          final player = createPlayer(
            obstacles: const <Rect>[fractionalObstacle],
            startPosition: scenario.start,
            readInput: () => input,
          );
          expect(player.collisionBody.overlaps(fractionalObstacle), isFalse);

          for (var frame = 0; frame < 120; frame++) {
            player.update(1);
            expect(
              player.collisionBody.overlaps(fractionalObstacle),
              isFalse,
              reason:
                  '${scenario.name} penetrated on frame $frame: '
                  '${player.collisionBody}',
            );
          }
        }
      },
    );

    test('allows legitimate corner sliding without false blocking', () {
      const upperWall = Rect.fromLTWH(180.1, 0, 90, 120);
      const lowerWall = Rect.fromLTWH(180.1, 120, 90, 150);

      // Starting inside the horizontal Float32 clearance band while moving
      // straight down must slide past the corner without snagging.
      final downInput = Vector2(0, 4.0 / PlayerMovement.defaultSpeed);
      final verticalSlider = createPlayer(
        obstacles: const <Rect>[lowerWall],
        startPosition: Vector2(171.09999084472656, 98.0),
        readInput: () => downInput,
      );

      for (var frame = 0; frame < 10; frame++) {
        verticalSlider.update(1);
        expect(verticalSlider.collisionBody.overlaps(lowerWall), isFalse);
      }
      expect(verticalSlider.collisionBody.bottom, greaterThan(lowerWall.top));

      // Snapping against an upper obstacle while moving down-right must still
      // slide smoothly across the seam onto an aligned obstacle below.
      final downRightInput = Vector2(
        2.0 / PlayerMovement.defaultSpeed,
        4.0 / PlayerMovement.defaultSpeed,
      );
      final wallSlider = createPlayer(
        obstacles: const <Rect>[upperWall, lowerWall],
        startPosition: Vector2(170.0, 40.0),
        readInput: () => downRightInput,
      );

      for (var frame = 0; frame < 30; frame++) {
        wallSlider.update(1);
        expect(wallSlider.collisionBody.overlaps(upperWall), isFalse);
        expect(wallSlider.collisionBody.overlaps(lowerWall), isFalse);
      }
      expect(wallSlider.collisionBody.bottom, greaterThan(lowerWall.top));
    });
  });

  group('PlayerCollisionResolver large movement', () {
    test('does not tunnel through an obstacle on a large step', () {
      final world = WorldBounds.centered(width: 2000, height: 200);
      final resolver = resolverWith(
        worldBounds: world,
        obstacles: <Rect>[obstacle],
      );
      final start = bodyAt(-500, 0);

      final result = resolver.resolve(body: start, delta: Vector2(1000, 0));
      final moved = start.translate(result.x, result.y);

      expect(result.x, closeTo(470, contactSlack));
      expect(moved.right, lessThanOrEqualTo(obstacle.left));
      expect(moved.right, lessThan(obstacle.left));
      expect(moved.overlaps(obstacle), isFalse);
    });
  });

  group('PlayerCollisionResolver invalid configuration', () {
    test('rejects non-positive world dimensions', () {
      expect(
        () => WorldBounds.centered(width: 0, height: 100),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds.centered(width: 100, height: -1),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds.centered(width: double.infinity, height: 100),
        throwsArgumentError,
      );
    });

    test('rejects inverted world bounds', () {
      expect(
        () => WorldBounds(left: 10, top: 0, right: 0, bottom: 10),
        throwsArgumentError,
      );
      expect(
        () => WorldBounds(left: 0, top: 10, right: 10, bottom: 0),
        throwsArgumentError,
      );
    });

    test('rejects a non-positive substep distance', () {
      expect(
        () => PlayerCollisionResolver(
          worldBounds: squareWorld,
          obstacles: const <Rect>[],
          maxSubstepDistance: 0,
        ),
        throwsArgumentError,
      );
    });

    test('centers a body larger than the world instead of throwing', () {
      final world = WorldBounds.centered(width: 100, height: 100);
      final resolver = resolverWith(worldBounds: world);
      final oversized = Rect.fromCenter(
        center: const Offset(50, 0),
        width: 200,
        height: 20,
      );

      final result = resolver.resolve(body: oversized, delta: Vector2(10, 0));
      final moved = oversized.translate(result.x, result.y);

      expect(result.x, closeTo(-50, 1e-6));
      expect(moved.center.dx, closeTo(world.center.x, 1e-6));
    });
  });
}
