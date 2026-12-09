import '../../inventory/domain/inventory_item.dart';

/// Coins the shop pays for one unit of [item].
///
/// The shop buys back at half the listed price, rounded down, and never pays
/// less than one coin for an item that has a price. Key items and unpriced
/// items are not sold.
int sellPriceOf(InventoryItem item) {
  if (item.price <= 0) {
    return 0;
  }
  final half = item.price ~/ 2;
  return half < 1 ? 1 : half;
}
