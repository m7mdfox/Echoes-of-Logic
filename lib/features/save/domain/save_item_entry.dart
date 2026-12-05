/// One carried item as stored in a save.
///
/// This is a persistence value object, not an item definition: it records only
/// identity and how many units the player owned. Resolving [itemId] back into an
/// `InventoryItem` belongs to the item catalog, so the save never duplicates
/// authored content.
final class SaveItemEntry {
  SaveItemEntry({required this.itemId, required this.quantity}) {
    if (itemId.trim().isEmpty) {
      throw ArgumentError.value(itemId, 'itemId', 'must not be empty');
    }
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'must be at least 1');
    }
  }

  /// Stable content identity of the item.
  final String itemId;

  /// Owned quantity; always at least one.
  final int quantity;

  @override
  bool operator ==(Object other) =>
      other is SaveItemEntry &&
      other.itemId == itemId &&
      other.quantity == quantity;

  @override
  int get hashCode => Object.hash(itemId, quantity);

  @override
  String toString() => 'SaveItemEntry($itemId x$quantity)';
}
