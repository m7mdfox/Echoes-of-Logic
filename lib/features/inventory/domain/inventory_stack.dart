import 'inventory_item.dart';

/// One carried item definition and how many of it the player owns.
///
/// Quantity is validated so a stack can never represent an empty slot; removing
/// the last unit removes the stack instead. Identity is the item [id], so two
/// stacks for the same content cannot coexist.
final class InventoryStack {
  InventoryStack({required this.item, required this.quantity}) {
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'must be at least 1');
    }
  }

  final InventoryItem item;

  /// Owned quantity; always at least one.
  final int quantity;

  /// A stack with [count] additional units.
  InventoryStack withAdditional(int count) {
    if (count < 1) {
      throw ArgumentError.value(count, 'count', 'must be at least 1');
    }
    return InventoryStack(item: item, quantity: quantity + count);
  }

  /// A stack with one unit fewer, or `null` when the last unit is removed.
  InventoryStack? withoutOne() =>
      quantity > 1 ? InventoryStack(item: item, quantity: quantity - 1) : null;

  @override
  bool operator ==(Object other) =>
      other is InventoryStack &&
      other.item.id == item.id &&
      other.quantity == quantity;

  @override
  int get hashCode => Object.hash(item.id, quantity);

  @override
  String toString() => 'InventoryStack(${item.id} x$quantity)';
}
