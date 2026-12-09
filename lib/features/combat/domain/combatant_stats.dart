/// Player resources used during a combat encounter.
///
/// Pure Dart: no Flutter, Flame or `dart:ui` imports.
final class PlayerCombatStats {
  PlayerCombatStats({
    required this.hp,
    required this.maxHp,
    required this.stamina,
    required this.maxStamina,
  }) {
    if (maxHp <= 0) {
      throw ArgumentError.value(maxHp, 'maxHp', 'must be positive');
    }
    if (hp < 0 || hp > maxHp) {
      throw ArgumentError.value(hp, 'hp', 'must be between 0 and maxHp');
    }
    if (maxStamina <= 0) {
      throw ArgumentError.value(maxStamina, 'maxStamina', 'must be positive');
    }
    if (stamina < 0 || stamina > maxStamina) {
      throw ArgumentError.value(
        stamina,
        'stamina',
        'must be between 0 and maxStamina',
      );
    }
  }

  final int hp;
  final int maxHp;
  final int stamina;
  final int maxStamina;

  bool get isDefeated => hp == 0;

  PlayerCombatStats copyWith({int? hp, int? stamina}) => PlayerCombatStats(
    hp: hp ?? this.hp,
    maxHp: maxHp,
    stamina: stamina ?? this.stamina,
    maxStamina: maxStamina,
  );

  /// Returns stats with [value] clamped to the current maximum HP.
  PlayerCombatStats withHp(int value) => copyWith(hp: value.clamp(0, maxHp));

  /// Returns stats with [value] clamped to the current maximum Stamina.
  PlayerCombatStats withStamina(int value) =>
      copyWith(stamina: value.clamp(0, maxStamina));

  /// Applies [amount] damage, clamped at zero HP.
  PlayerCombatStats takeDamage(int amount) =>
      withHp(hp - amount.clamp(0, maxHp));

  /// Restores [amount] HP, clamped at maximum HP.
  PlayerCombatStats restoreHealth(int amount) =>
      withHp(hp + amount.clamp(0, maxHp));

  /// Restores [amount] Stamina, clamped at maximum Stamina.
  PlayerCombatStats restoreStamina(int amount) =>
      withStamina(stamina + amount.clamp(0, maxStamina));

  @override
  bool operator ==(Object other) =>
      other is PlayerCombatStats &&
      other.hp == hp &&
      other.maxHp == maxHp &&
      other.stamina == stamina &&
      other.maxStamina == maxStamina;

  @override
  int get hashCode => Object.hash(hp, maxHp, stamina, maxStamina);

  @override
  String toString() =>
      'PlayerCombatStats(hp: $hp/$maxHp, stamina: $stamina/$maxStamina)';
}

/// Enemy resources used during a combat encounter.
///
/// The Spare value is intentionally independent of HP: it models progress
/// toward resolving the encounter through mercy.
final class EnemyCombatStats {
  EnemyCombatStats({
    required this.hp,
    required this.maxHp,
    required this.spare,
    required this.spareThreshold,
  }) {
    if (maxHp <= 0) {
      throw ArgumentError.value(maxHp, 'maxHp', 'must be positive');
    }
    if (hp < 0 || hp > maxHp) {
      throw ArgumentError.value(hp, 'hp', 'must be between 0 and maxHp');
    }
    if (spareThreshold <= 0) {
      throw ArgumentError.value(
        spareThreshold,
        'spareThreshold',
        'must be positive',
      );
    }
    if (spare < 0 || spare > spareThreshold) {
      throw ArgumentError.value(
        spare,
        'spare',
        'must be between 0 and spareThreshold',
      );
    }
  }

  final int hp;
  final int maxHp;
  final int spare;
  final int spareThreshold;

  bool get isDefeated => hp == 0;

  bool get isSpared => spare >= spareThreshold;

  EnemyCombatStats copyWith({int? hp, int? spare}) => EnemyCombatStats(
    hp: hp ?? this.hp,
    maxHp: maxHp,
    spare: spare ?? this.spare,
    spareThreshold: spareThreshold,
  );

  /// Returns stats with [value] clamped to the current maximum HP.
  EnemyCombatStats withHp(int value) => copyWith(hp: value.clamp(0, maxHp));

  /// Returns stats with [value] clamped to the Spare threshold.
  EnemyCombatStats withSpare(int value) =>
      copyWith(spare: value.clamp(0, spareThreshold));

  /// Applies [amount] damage, clamped at zero HP.
  EnemyCombatStats takeDamage(int amount) =>
      withHp(hp - amount.clamp(0, maxHp));

  /// Adds [amount] Spare progress, clamped at the Spare threshold.
  EnemyCombatStats addSpare(int amount) =>
      withSpare(spare + amount.clamp(0, spareThreshold));

  @override
  bool operator ==(Object other) =>
      other is EnemyCombatStats &&
      other.hp == hp &&
      other.maxHp == maxHp &&
      other.spare == spare &&
      other.spareThreshold == spareThreshold;

  @override
  int get hashCode => Object.hash(hp, maxHp, spare, spareThreshold);

  @override
  String toString() =>
      'EnemyCombatStats(hp: $hp/$maxHp, spare: $spare/$spareThreshold)';
}
