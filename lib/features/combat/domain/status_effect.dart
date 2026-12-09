/// Extensible combat status effect contract.
///
/// A status effect is immutable content. `CombatEngine` owns when it is applied,
/// when it ticks and when it expires; new effects can be added by implementing
/// this interface and registering them in [StatusEffectRegistry].
abstract interface class IStatusEffect {
  String get id;

  String get displayName;

  int get defaultDurationTurns;

  /// Whether an affected combatant loses the whole turn.
  bool get preventsTurnAction;

  /// Multiplier applied to damage this combatant deals.
  double get outgoingDamageMultiplier;

  /// Multiplier applied to damage this combatant receives.
  double get incomingDamageMultiplier;

  String applyMessage(String targetName);

  String expireMessage(String targetName);
}

/// Sleeping combatants skip their turn until the effect expires.
final class SleepEffect implements IStatusEffect {
  const SleepEffect();

  @override
  String get id => 'sleep';

  @override
  String get displayName => 'Sleep';

  @override
  int get defaultDurationTurns => 3;

  @override
  bool get preventsTurnAction => true;

  @override
  double get outgoingDamageMultiplier => 1;

  @override
  double get incomingDamageMultiplier => 1;

  @override
  String applyMessage(String targetName) =>
      '$targetName falls into a logic sleep.';

  @override
  String expireMessage(String targetName) => '$targetName wakes from Sleep.';
}

/// Weakened combatants deal half damage while the effect is active.
final class WeaknessEffect implements IStatusEffect {
  const WeaknessEffect();

  @override
  String get id => 'weakness';

  @override
  String get displayName => 'Weakness';

  @override
  int get defaultDurationTurns => 2;

  @override
  bool get preventsTurnAction => false;

  @override
  double get outgoingDamageMultiplier => 0.5;

  @override
  double get incomingDamageMultiplier => 1;

  @override
  String applyMessage(String targetName) => '$targetName is weakened.';

  @override
  String expireMessage(String targetName) =>
      '$targetName recovers from Weakness.';
}

/// Immutable active effect with its remaining turn count.
final class StatusEffectInstance {
  StatusEffectInstance({required this.effect, required this.remainingTurns}) {
    if (remainingTurns < 1) {
      throw ArgumentError.value(
        remainingTurns,
        'remainingTurns',
        'must be positive',
      );
    }
  }

  final IStatusEffect effect;
  final int remainingTurns;

  String get id => effect.id;

  String get badgeLabel =>
      '${effect.displayName.toUpperCase()} ($remainingTurns)';

  /// The effect after one affected turn has passed.
  ///
  /// Returns `null` when this was the last turn, so the caller removes it.
  StatusEffectInstance? nextTurn() => remainingTurns <= 1
      ? null
      : StatusEffectInstance(
          effect: effect,
          remainingTurns: remainingTurns - 1,
        );

  @override
  bool operator ==(Object other) =>
      other is StatusEffectInstance &&
      other.effect == effect &&
      other.remainingTurns == remainingTurns;

  @override
  int get hashCode => Object.hash(effect, remainingTurns);

  @override
  String toString() => 'StatusEffectInstance($id, $remainingTurns turns)';
}

/// Known effects, looked up by the id used in ability and enemy JSON.
final class StatusEffectRegistry {
  const StatusEffectRegistry._();

  static const SleepEffect sleep = SleepEffect();
  static const WeaknessEffect weakness = WeaknessEffect();

  static final Map<String, IStatusEffect> _effects = <String, IStatusEffect>{
    sleep.id: sleep,
    weakness.id: weakness,
  };

  static IStatusEffect? byId(String? id) {
    final key = id?.trim();
    if (key == null || key.isEmpty) {
      return null;
    }
    return _effects[key];
  }

  /// Applies or refreshes [effectId] on [current].
  ///
  /// A matching id is replaced, so a second application restarts its duration
  /// instead of stacking a duplicate badge.
  static List<StatusEffectInstance> apply({
    required Iterable<StatusEffectInstance> current,
    required String effectId,
    int? durationTurns,
  }) {
    final effect = byId(effectId);
    if (effect == null) {
      throw ArgumentError.value(effectId, 'effectId', 'is not registered');
    }
    final duration = durationTurns ?? effect.defaultDurationTurns;
    if (duration < 1) {
      throw ArgumentError.value(duration, 'durationTurns', 'must be positive');
    }
    return List<StatusEffectInstance>.unmodifiable(<StatusEffectInstance>[
      for (final active in current)
        if (active.id != effect.id) active,
      StatusEffectInstance(effect: effect, remainingTurns: duration),
    ]);
  }

  static bool preventsAction(Iterable<StatusEffectInstance> effects) =>
      effects.any((active) => active.effect.preventsTurnAction);

  static double outgoingMultiplier(Iterable<StatusEffectInstance> effects) =>
      effects.fold<double>(
        1,
        (value, active) => value * active.effect.outgoingDamageMultiplier,
      );

  static double incomingMultiplier(Iterable<StatusEffectInstance> effects) =>
      effects.fold<double>(
        1,
        (value, active) => value * active.effect.incomingDamageMultiplier,
      );
}

/// Result of ticking one combatant's effects by a turn.
final class StatusEffectTick {
  const StatusEffectTick({required this.remaining, required this.expired});

  final List<StatusEffectInstance> remaining;
  final List<IStatusEffect> expired;

  bool get isEmpty => remaining.isEmpty;
}

/// Decrements every active effect once and returns the expired effects.
StatusEffectTick tickStatusEffects(Iterable<StatusEffectInstance> effects) {
  final remaining = <StatusEffectInstance>[];
  final expired = <IStatusEffect>[];
  for (final active in effects) {
    final next = active.nextTurn();
    if (next == null) {
      expired.add(active.effect);
    } else {
      remaining.add(next);
    }
  }
  return StatusEffectTick(
    remaining: List<StatusEffectInstance>.unmodifiable(remaining),
    expired: List<IStatusEffect>.unmodifiable(expired),
  );
}

/// Applies a base damage value with outgoing and incoming multipliers.
///
/// A positive base always deals at least 1, so weakness cannot make an attack
/// harmless.
int scaledDamage(
  int baseDamage, {
  double outgoingMultiplier = 1,
  double incomingMultiplier = 1,
}) {
  if (baseDamage <= 0) {
    return 0;
  }
  final scaled = (baseDamage * outgoingMultiplier * incomingMultiplier).round();
  return scaled < 1 ? 1 : scaled;
}
