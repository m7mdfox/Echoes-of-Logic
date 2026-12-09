/// Effect applied when an inventory item is consumed.
///
/// Effects are plain data. The domain never applies them, so a future health or
/// combat system decides what a consumed effect means. New variants are added
/// only with an approved gameplay mechanic.
sealed class ItemEffect {
  const ItemEffect();
}

/// Restores stamina when consumed.
final class RestoreStaminaEffect extends ItemEffect {
  RestoreStaminaEffect({required this.amount}) {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
  }

  final int amount;

  @override
  bool operator ==(Object other) =>
      other is RestoreStaminaEffect && other.amount == amount;

  @override
  int get hashCode => Object.hash(RestoreStaminaEffect, amount);

  @override
  String toString() => 'RestoreStaminaEffect(amount: $amount)';
}

/// Restores health when consumed.
final class RestoreHealthEffect extends ItemEffect {
  RestoreHealthEffect({required this.amount}) {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'must be positive');
    }
  }

  /// Health points restored on consumption.
  final int amount;

  @override
  bool operator ==(Object other) =>
      other is RestoreHealthEffect && other.amount == amount;

  @override
  int get hashCode => Object.hash(RestoreHealthEffect, amount);

  @override
  String toString() => 'RestoreHealthEffect(amount: $amount)';
}
