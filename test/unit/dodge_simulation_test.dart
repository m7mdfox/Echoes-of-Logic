import 'package:echoes_of_logic/features/combat/domain/attack_pattern_definition.dart';
import 'package:echoes_of_logic/features/combat/domain/dodge_simulation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DodgeProjectileSpawn projectile({
    double spawnTime = 0,
    double x = 0,
    double y = 0,
    double vx = 0,
    double vy = 0,
    double radius = 7,
  }) => DodgeProjectileSpawn(
    spawnTimeSeconds: spawnTime,
    startX: x,
    startY: y,
    velocityX: vx,
    velocityY: vy,
    radius: radius,
  );

  DodgeSimulation simulation({
    double duration = 2,
    List<DodgeProjectileSpawn> projectiles = const <DodgeProjectileSpawn>[],
    double boxWidth = 100,
    double boxHeight = 100,
  }) => DodgeSimulation(
    boxWidth: boxWidth,
    boxHeight: boxHeight,
    durationSeconds: duration,
    invulnerabilitySeconds: 0.5,
    projectiles: projectiles,
    soulRadius: 5,
    soulSpeed: 100,
  );

  test('moves the soul with analog input', () {
    final sim = simulation();

    sim.step(0.1, inputX: 1, inputY: 0);

    expect(sim.soulX, closeTo(10, 1e-9));
    expect(sim.soulY, closeTo(0, 1e-9));
  });

  test('normalizes diagonal input so it is not faster', () {
    final sim = simulation(boxWidth: 1000, boxHeight: 1000);

    sim.step(1, inputX: 1, inputY: 1);

    final distance = (sim.soulX * sim.soulX + sim.soulY * sim.soulY);
    expect(distance, closeTo(100 * 100, 1e-6));
  });

  test('clamps the soul strictly inside the box', () {
    final sim = simulation();

    for (var i = 0; i < 20; i++) {
      sim.step(0.1, inputX: 1, inputY: 1);
    }

    expect(sim.soulX, closeTo(45, 1e-9));
    expect(sim.soulY, closeTo(45, 1e-9));
  });

  test('spawns and moves projectiles deterministically', () {
    final sim = simulation(
      projectiles: <DodgeProjectileSpawn>[projectile(x: -20, vx: 100)],
    );

    sim.step(0.1, inputX: 0, inputY: 0);

    expect(sim.activeProjectiles, hasLength(1));
    expect(sim.activeProjectiles.single.x, closeTo(-10, 1e-9));
  });

  test('projectile collision increments hits and respects i-frames', () {
    final sim = simulation(projectiles: <DodgeProjectileSpawn>[projectile()]);

    sim.step(0.01, inputX: 0, inputY: 0);
    expect(sim.hitsTaken, 1);
    expect(sim.invulnerabilityRemaining, closeTo(0.5, 1e-9));

    sim.step(0.1, inputX: 0, inputY: 0);
    expect(sim.hitsTaken, 1);
    expect(sim.invulnerabilityRemaining, closeTo(0.4, 1e-9));

    sim.step(0.4, inputX: 0, inputY: 0);
    expect(sim.hitsTaken, 2);
  });

  test('marks the run finished at its duration', () {
    final sim = simulation(duration: 0.2);

    sim.step(0.1, inputX: 0, inputY: 0);
    expect(sim.isFinished, isFalse);

    sim.step(0.1, inputX: 0, inputY: 0);
    expect(sim.isFinished, isTrue);
    expect(sim.elapsedSeconds, closeTo(0.2, 1e-9));
  });
}
