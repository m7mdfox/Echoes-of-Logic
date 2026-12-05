import 'save_item_entry.dart';

/// Immutable description of everything a save restores today.
///
/// Pure Dart: no Flutter, Flame, `dart:ui`, `drift` or `core` imports. The
/// snapshot is the contract between persistence and presentation, so the
/// database row and the in-memory restore path cannot drift apart. Quest,
/// combat and world-flag state are not modelled yet.
final class GameSaveSnapshot {
  GameSaveSnapshot({
    required this.schemaVersion,
    required this.slotId,
    required this.regionId,
    required this.playerX,
    required this.playerY,
    required this.updatedAtUtc,
    Iterable<SaveItemEntry> inventoryItems = const <SaveItemEntry>[],
  }) : inventoryItems = List<SaveItemEntry>.unmodifiable(inventoryItems) {
    if (schemaVersion < 1) {
      throw ArgumentError.value(
        schemaVersion,
        'schemaVersion',
        'must be at least 1',
      );
    }
    if (slotId.trim().isEmpty) {
      throw ArgumentError.value(slotId, 'slotId', 'must not be empty');
    }
    if (regionId.trim().isEmpty) {
      throw ArgumentError.value(regionId, 'regionId', 'must not be empty');
    }
    if (!playerX.isFinite) {
      throw ArgumentError.value(playerX, 'playerX', 'must be finite');
    }
    if (!playerY.isFinite) {
      throw ArgumentError.value(playerY, 'playerY', 'must be finite');
    }
    if (!updatedAtUtc.isUtc) {
      throw ArgumentError.value(updatedAtUtc, 'updatedAtUtc', 'must be UTC');
    }
    final seenItemIds = <String>{};
    for (final item in this.inventoryItems) {
      if (!seenItemIds.add(item.itemId)) {
        throw ArgumentError.value(
          item.itemId,
          'inventoryItems',
          'must not contain duplicate item ids',
        );
      }
    }
  }

  /// Shape version of the persisted data; compared against the current app
  /// version before decoding.
  final int schemaVersion;

  /// Slot this snapshot belongs to.
  final String slotId;

  /// Identity of the world definition the position belongs to.
  final String regionId;

  /// Player component position in world space.
  final double playerX;
  final double playerY;

  /// When the save was written, always in UTC.
  final DateTime updatedAtUtc;

  /// Carried items in acquisition order; unmodifiable and unique by item id.
  final List<SaveItemEntry> inventoryItems;

  @override
  bool operator ==(Object other) {
    if (other is! GameSaveSnapshot ||
        other.schemaVersion != schemaVersion ||
        other.slotId != slotId ||
        other.regionId != regionId ||
        other.playerX != playerX ||
        other.playerY != playerY ||
        other.updatedAtUtc != updatedAtUtc ||
        other.inventoryItems.length != inventoryItems.length) {
      return false;
    }
    for (var index = 0; index < inventoryItems.length; index++) {
      if (other.inventoryItems[index] != inventoryItems[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    slotId,
    regionId,
    playerX,
    playerY,
    updatedAtUtc,
    Object.hashAll(inventoryItems),
  );

  @override
  String toString() =>
      'GameSaveSnapshot($slotId, $regionId, $playerX, $playerY, '
      '${inventoryItems.length} items)';
}
