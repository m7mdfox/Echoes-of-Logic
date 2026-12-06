import 'inventory_item.dart';

/// Read-only lookup of authored item definitions by identity.
///
/// Saves persist only item ids and quantities, so restoring a bag needs this
/// map to turn an id back into an [InventoryItem]. No item content is authored
/// yet, which is why the default catalog is empty: an id that is not in the
/// catalog simply cannot be restored and is skipped by the caller.
final class ItemCatalog {
  /// An empty catalog.
  const ItemCatalog() : _items = const <String, InventoryItem>{};

  /// A catalog over [items], keyed by `InventoryItem.id`.
  ///
  /// A later definition for the same id replaces the earlier one.
  ItemCatalog.of(Iterable<InventoryItem> items)
    : _items = <String, InventoryItem>{for (final item in items) item.id: item};

  final Map<String, InventoryItem> _items;

  /// The definition for [itemId], or `null` when it is not authored.
  InventoryItem? itemFor(String itemId) => _items[itemId];

  /// Every authored definition, in insertion order.
  Iterable<InventoryItem> get items => _items.values;

  /// Number of authored definitions.
  int get length => _items.length;

  /// Whether no definitions are authored.
  bool get isEmpty => _items.isEmpty;
}
