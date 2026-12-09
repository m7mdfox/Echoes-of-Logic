import 'inventory_item.dart';
import 'item_effect.dart';

/// Authored item content, including shop and effect fields.
final class ItemDefinition {
  ItemDefinition({
    required String id,
    required String name,
    required this.category,
    required String description,
    this.price = 0,
    this.healHp = 0,
    this.restoreStamina = 0,
  }) : id = id.trim(),
       name = name.trim(),
       description = description.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (this.description.isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'must not be empty',
      );
    }
    if (price < 0) {
      throw ArgumentError.value(price, 'price', 'must not be negative');
    }
    if (healHp < 0) {
      throw ArgumentError.value(healHp, 'healHp', 'must not be negative');
    }
    if (restoreStamina < 0) {
      throw ArgumentError.value(
        restoreStamina,
        'restoreStamina',
        'must not be negative',
      );
    }
    if (healHp > 0 && restoreStamina > 0) {
      throw ArgumentError('An item may restore HP or Stamina, not both.');
    }
  }

  final String id;
  final String name;
  final ItemCategory category;
  final String description;
  final int price;
  final int healHp;
  final int restoreStamina;

  ItemEffect? get effect {
    if (healHp > 0) {
      return RestoreHealthEffect(amount: healHp);
    }
    if (restoreStamina > 0) {
      return RestoreStaminaEffect(amount: restoreStamina);
    }
    return null;
  }

  InventoryItem toInventoryItem() => InventoryItem(
    id: id,
    name: name,
    description: description,
    effect: effect,
    category: category,
    price: price,
  );

  @override
  bool operator ==(Object other) =>
      other is ItemDefinition &&
      other.id == id &&
      other.name == name &&
      other.category == category &&
      other.description == description &&
      other.price == price &&
      other.healHp == healHp &&
      other.restoreStamina == restoreStamina;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    category,
    description,
    price,
    healHp,
    restoreStamina,
  );
}
