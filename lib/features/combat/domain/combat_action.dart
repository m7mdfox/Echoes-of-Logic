/// Player intent during the `playerTurn` phase.
sealed class CombatAction {
  const CombatAction();
}

/// Perform the basic FIGHT strike.
final class BasicFightAction extends CombatAction {
  const BasicFightAction();
}

/// Choose an authored ACT option, adding Spare progress.
final class ActAction extends CombatAction {
  ActAction(String actId) : actId = actId.trim() {
    if (this.actId.isEmpty) {
      throw ArgumentError.value(actId, 'actId', 'must not be empty');
    }
  }

  final String actId;
}

/// Use a named special ability.
final class UseSkillAction extends CombatAction {
  UseSkillAction(String skillId) : skillId = skillId.trim() {
    if (this.skillId.isEmpty) {
      throw ArgumentError.value(skillId, 'skillId', 'must not be empty');
    }
  }

  final String skillId;
}

/// Consume an inventory item and apply its resolved healing amount.
///
/// The controller resolves the inventory effect before constructing the
/// action, keeping the combat engine independent of the inventory feature.
final class UseItemAction extends CombatAction {
  UseItemAction(String itemId, {this.healAmount = 0, this.restoreStamina = 0})
    : itemId = itemId.trim() {
    if (this.itemId.isEmpty) {
      throw ArgumentError.value(itemId, 'itemId', 'must not be empty');
    }
    if (healAmount < 0) {
      throw ArgumentError.value(
        healAmount,
        'healAmount',
        'must not be negative',
      );
    }
    if (restoreStamina < 0) {
      throw ArgumentError.value(
        restoreStamina,
        'restoreStamina',
        'must not be negative',
      );
    }
  }

  final String itemId;
  final int healAmount;
  final int restoreStamina;
}

/// Offer mercy, increasing the enemy's Spare progress.
final class MercyAction extends CombatAction {
  const MercyAction();
}
