import 'item_effect.dart';

/// Broad inventory grouping.
enum ItemCategory { consumable, keyItem }

/// Format-independent definition of an item the player can carry.
///
/// This is authored content, not a carried quantity: see `InventoryStack` for
/// an item plus how many of it the player owns. Copy fields are validated at
/// construction so a malformed item cannot enter the inventory, and no Flutter,
/// Flame, `dart:ui` or `core` type appears here.
final class InventoryItem {
  InventoryItem({
    required this.id,
    required this.name,
    required this.description,
    this.effect,
    this.category = ItemCategory.consumable,
    this.price = 0,
  }) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    if (description.trim().isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'must not be empty',
      );
    }
  }

  /// Stable content identity, used to merge carried quantities.
  final String id;

  /// Player-facing name.
  final String name;

  /// Player-facing description shown in the inventory panel.
  final String description;

  /// Effect applied on consumption, or `null` when the item is not consumable.
  final ItemEffect? effect;

  final ItemCategory category;

  /// Shop price in coins; zero for key items and unsold items.
  final int price;

  /// Whether this item can be consumed to apply [effect].
  bool get isUsable => effect != null && category == ItemCategory.consumable;

  bool get isKeyItem => category == ItemCategory.keyItem;

  @override
  bool operator ==(Object other) =>
      other is InventoryItem &&
      other.id == id &&
      other.name == name &&
      other.description == description &&
      other.effect == effect &&
      other.category == category &&
      other.price == price;

  @override
  int get hashCode =>
      Object.hash(id, name, description, effect, category, price);

  @override
  String toString() => 'InventoryItem(id: $id)';
}
