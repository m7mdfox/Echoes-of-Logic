import 'package:echoes_of_logic/game/movement/player_movement.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const movement = PlayerMovement(speed: 100);

  group('PlayerMovement', () {
    test('moves horizontally at the configured speed', () {
      final delta = movement.deltaFor(Vector2(1, 0), 0.5);

      expect(delta.x, closeTo(50, 1e-9));
      expect(delta.y, closeTo(0, 1e-9));
    });

    test('moves vertically at the configured speed', () {
      final delta = movement.deltaFor(Vector2(0, -1), 0.5);

      expect(delta.x, closeTo(0, 1e-9));
      expect(delta.y, closeTo(-50, 1e-9));
    });

    test('normalizes diagonal input to the configured speed', () {
      final delta = movement.deltaFor(Vector2(1, 1), 1);

      expect(delta.length, closeTo(100, 1e-4));
      expect(delta.x, closeTo(delta.y, 1e-6));
      expect(delta.x, closeTo(70.710678, 1e-4));
    });

    test('preserves partial analog input', () {
      final delta = movement.deltaFor(Vector2(0.5, 0), 1);

      expect(delta.length, closeTo(50, 1e-9));
    });

    test('does not drift without input', () {
      final delta = movement.deltaFor(Vector2.zero(), 1);

      expect(delta, Vector2.zero());
    });

    test('does not mutate the caller input vector', () {
      final input = Vector2(1, 1);

      movement.deltaFor(input, 1);

      expect(input, Vector2(1, 1));
    });
  });
}
