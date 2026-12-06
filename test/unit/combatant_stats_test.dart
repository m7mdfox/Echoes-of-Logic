import 'package:echoes_of_logic/features/combat/domain/combatant_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlayerCombatStats', () {
    test('validates health and stamina ranges', () {
      expect(
        () => PlayerCombatStats(hp: 21, maxHp: 20, stamina: 5, maxStamina: 10),
        throwsArgumentError,
      );
      expect(
        () => PlayerCombatStats(hp: 10, maxHp: 0, stamina: 5, maxStamina: 10),
        throwsArgumentError,
      );
      expect(
        () => PlayerCombatStats(hp: 10, maxHp: 20, stamina: 11, maxStamina: 10),
        throwsArgumentError,
      );
    });

    test('clamps damage, healing, and stamina changes', () {
      final stats = PlayerCombatStats(
        hp: 10,
        maxHp: 20,
        stamina: 5,
        maxStamina: 20,
      );

      expect(stats.takeDamage(99).hp, 0);
      expect(stats.restoreHealth(99).hp, 20);
      expect(stats.withStamina(99).stamina, 20);
      expect(stats.withStamina(-5).stamina, 0);
    });

    test('compares by value', () {
      expect(
        PlayerCombatStats(hp: 10, maxHp: 20, stamina: 5, maxStamina: 10),
        PlayerCombatStats(hp: 10, maxHp: 20, stamina: 5, maxStamina: 10),
      );
    });
  });

  group('EnemyCombatStats', () {
    test('validates health and spare ranges', () {
      expect(
        () =>
            EnemyCombatStats(hp: 25, maxHp: 24, spare: 0, spareThreshold: 100),
        throwsArgumentError,
      );
      expect(
        () => EnemyCombatStats(
          hp: 24,
          maxHp: 24,
          spare: 101,
          spareThreshold: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => EnemyCombatStats(hp: 24, maxHp: 24, spare: 0, spareThreshold: 0),
        throwsArgumentError,
      );
    });

    test('clamps HP and Spare changes', () {
      final stats = EnemyCombatStats(
        hp: 12,
        maxHp: 24,
        spare: 40,
        spareThreshold: 100,
      );

      expect(stats.takeDamage(99).hp, 0);
      expect(stats.addSpare(99).spare, 100);
      expect(stats.addSpare(99).isSpared, isTrue);
      expect(stats.withSpare(-1).spare, 0);
    });

    test('compares by value', () {
      expect(
        EnemyCombatStats(hp: 12, maxHp: 24, spare: 40, spareThreshold: 100),
        EnemyCombatStats(hp: 12, maxHp: 24, spare: 40, spareThreshold: 100),
      );
    });
  });
}
