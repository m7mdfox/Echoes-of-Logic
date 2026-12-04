import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/game/movement/companion_follow.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('target is behind the protagonist based on facing', () {
    final target = CompanionFollow.targetBehind(
      Vector2(10, 20),
      CharacterFacing.down,
      distance: 48,
    );
    expect(target.x, closeTo(10, 1e-9));
    expect(target.y, closeTo(20 - 48, 1e-9));
  });

  test('target flips for up facing', () {
    final target = CompanionFollow.targetBehind(
      Vector2(0, 0),
      CharacterFacing.up,
      distance: 10,
    );
    expect(target.y, closeTo(10, 1e-9));
  });

  test('smooth step is frame-rate independent in total', () {
    final desired = Vector2(100, 0);
    // One 1s step vs ten 0.1s steps should land close.
    final one = CompanionFollow.smoothStep(desired, 1.0, speed: 6.0);
    var pos = Vector2.zero();
    var remaining = desired.clone();
    for (var i = 0; i < 10; i++) {
      final step = CompanionFollow.smoothStep(remaining, 0.1, speed: 6.0);
      pos.add(step);
      remaining.sub(step);
    }
    expect(pos.x, closeTo(one.x, 1e-4));
  });

  test('smooth step returns zero for zero dt', () {
    expect(CompanionFollow.smoothStep(Vector2(10, 10), 0).isZero(), isTrue);
  });

  test('direction vectors are unit length', () {
    for (final f in [
      CharacterFacing.down,
      CharacterFacing.up,
      CharacterFacing.left,
      CharacterFacing.right,
    ]) {
      expect(CompanionFollow.directionFor(f).length, closeTo(1, 1e-9));
    }
  });
}
