import 'save_item_entry.dart';
import 'save_quest_entry.dart';

/// Immutable description of everything a save restores today.
///
/// Pure Dart: no Flutter, Flame, `dart:ui`, `drift` or `core` imports. The
/// snapshot is the contract between persistence and presentation, so the
/// database row and the in-memory restore path cannot drift apart.
final class GameSaveSnapshot {
  /// Party member id of the Guardian companion.
  ///
  /// The id is the character id used by the world content, so a restored save
  /// can hand the same character to the engine.
  static const String guardianMemberId = 'guardian';

  GameSaveSnapshot({
    required this.schemaVersion,
    required this.slotId,
    required this.regionId,
    required this.playerX,
    required this.playerY,
    required this.updatedAtUtc,
    Iterable<SaveItemEntry> inventoryItems = const <SaveItemEntry>[],
    Iterable<SaveQuestEntry> quests = const <SaveQuestEntry>[],
    Iterable<String> defeatedEnemyIds = const <String>[],
    this.coins = 30,
    Iterable<String> collectedPickupIds = const <String>[],
    Iterable<String> partyMemberIds = const <String>[],
    Iterable<String> solvedPuzzleIds = const <String>[],
  }) : inventoryItems = List<SaveItemEntry>.unmodifiable(inventoryItems),
       quests = List<SaveQuestEntry>.unmodifiable(quests),
       defeatedEnemyIds = List<String>.unmodifiable(
         defeatedEnemyIds.map((id) => id.trim()),
       ),
       collectedPickupIds = List<String>.unmodifiable(
         collectedPickupIds.map((id) => id.trim()),
       ),
       partyMemberIds = List<String>.unmodifiable(
         partyMemberIds.map((id) => id.trim()),
       ),
       solvedPuzzleIds = List<String>.unmodifiable(
         solvedPuzzleIds.map((id) => id.trim()),
       ) {
    if (coins < 0) {
      throw ArgumentError.value(coins, 'coins', 'must not be negative');
    }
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
    final seenQuestIds = <String>{};
    for (final quest in this.quests) {
      if (!seenQuestIds.add(quest.questId)) {
        throw ArgumentError.value(
          quest.questId,
          'quests',
          'must not contain duplicate quest ids',
        );
      }
    }
    final seenPickupIds = <String>{};
    for (final pickupId in this.collectedPickupIds) {
      if (pickupId.isEmpty) {
        throw ArgumentError.value(
          pickupId,
          'collectedPickupIds',
          'must not contain empty ids',
        );
      }
      if (!seenPickupIds.add(pickupId)) {
        throw ArgumentError.value(
          pickupId,
          'collectedPickupIds',
          'must not contain duplicate ids',
        );
      }
    }
    final seenPartyIds = <String>{};
    for (final memberId in this.partyMemberIds) {
      if (memberId.isEmpty) {
        throw ArgumentError.value(
          memberId,
          'partyMemberIds',
          'must not contain empty ids',
        );
      }
      if (!seenPartyIds.add(memberId)) {
        throw ArgumentError.value(
          memberId,
          'partyMemberIds',
          'must not contain duplicate ids',
        );
      }
    }
    final seenEnemyIds = <String>{};
    for (final enemyId in this.defeatedEnemyIds) {
      if (enemyId.isEmpty) {
        throw ArgumentError.value(
          enemyId,
          'defeatedEnemyIds',
          'must not contain empty ids',
        );
      }
      if (!seenEnemyIds.add(enemyId)) {
        throw ArgumentError.value(
          enemyId,
          'defeatedEnemyIds',
          'must not contain duplicate ids',
        );
      }
    }
    final seenPuzzleIds = <String>{};
    for (final puzzleId in this.solvedPuzzleIds) {
      if (puzzleId.isEmpty) {
        throw ArgumentError.value(
          puzzleId,
          'solvedPuzzleIds',
          'must not contain empty ids',
        );
      }
      if (!seenPuzzleIds.add(puzzleId)) {
        throw ArgumentError.value(
          puzzleId,
          'solvedPuzzleIds',
          'must not contain duplicate ids',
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

  /// Quest progress in content order; unmodifiable and unique by quest id.
  final List<SaveQuestEntry> quests;

  /// Resolved overworld enemy placement ids; unmodifiable and unique.
  final List<String> defeatedEnemyIds;

  /// Player currency; never negative.
  final int coins;

  /// Overworld pickup ids already collected; unmodifiable and unique.
  final List<String> collectedPickupIds;

  /// Recruited party member ids; unmodifiable and unique.
  ///
  /// The protagonist is always present and is not listed. The Guardian appears
  /// here once recruited, which is what makes a resumed session keep her in the
  /// party and in the battle.
  final List<String> partyMemberIds;

  /// Puzzle ids already solved; unmodifiable and unique.
  final List<String> solvedPuzzleIds;

  /// Returns a copy with the given fields replaced.
  GameSaveSnapshot copyWith({
    int? schemaVersion,
    String? slotId,
    String? regionId,
    double? playerX,
    double? playerY,
    DateTime? updatedAtUtc,
    Iterable<SaveItemEntry>? inventoryItems,
    Iterable<SaveQuestEntry>? quests,
    Iterable<String>? defeatedEnemyIds,
    int? coins,
    Iterable<String>? collectedPickupIds,
    Iterable<String>? partyMemberIds,
    Iterable<String>? solvedPuzzleIds,
  }) {
    return GameSaveSnapshot(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      slotId: slotId ?? this.slotId,
      regionId: regionId ?? this.regionId,
      playerX: playerX ?? this.playerX,
      playerY: playerY ?? this.playerY,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      inventoryItems: inventoryItems ?? this.inventoryItems,
      quests: quests ?? this.quests,
      defeatedEnemyIds: defeatedEnemyIds ?? this.defeatedEnemyIds,
      coins: coins ?? this.coins,
      collectedPickupIds: collectedPickupIds ?? this.collectedPickupIds,
      partyMemberIds: partyMemberIds ?? this.partyMemberIds,
      solvedPuzzleIds: solvedPuzzleIds ?? this.solvedPuzzleIds,
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! GameSaveSnapshot ||
        other.schemaVersion != schemaVersion ||
        other.slotId != slotId ||
        other.regionId != regionId ||
        other.playerX != playerX ||
        other.playerY != playerY ||
        other.updatedAtUtc != updatedAtUtc ||
        other.inventoryItems.length != inventoryItems.length ||
        other.quests.length != quests.length ||
        other.defeatedEnemyIds.length != defeatedEnemyIds.length ||
        other.coins != coins ||
        other.collectedPickupIds.length != collectedPickupIds.length ||
        other.partyMemberIds.length != partyMemberIds.length ||
        other.solvedPuzzleIds.length != solvedPuzzleIds.length) {
      return false;
    }
    for (var index = 0; index < inventoryItems.length; index++) {
      if (other.inventoryItems[index] != inventoryItems[index]) {
        return false;
      }
    }
    for (var index = 0; index < quests.length; index++) {
      if (other.quests[index] != quests[index]) {
        return false;
      }
    }
    for (var index = 0; index < defeatedEnemyIds.length; index++) {
      if (other.defeatedEnemyIds[index] != defeatedEnemyIds[index]) {
        return false;
      }
    }
    for (var index = 0; index < collectedPickupIds.length; index++) {
      if (other.collectedPickupIds[index] != collectedPickupIds[index]) {
        return false;
      }
    }
    for (var index = 0; index < partyMemberIds.length; index++) {
      if (other.partyMemberIds[index] != partyMemberIds[index]) {
        return false;
      }
    }
    for (var index = 0; index < solvedPuzzleIds.length; index++) {
      if (other.solvedPuzzleIds[index] != solvedPuzzleIds[index]) {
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
    Object.hashAll(quests),
    Object.hashAll(defeatedEnemyIds),
    coins,
    Object.hashAll(collectedPickupIds),
    Object.hashAll(partyMemberIds),
    Object.hashAll(solvedPuzzleIds),
  );

  @override
  String toString() =>
      'GameSaveSnapshot($slotId, $regionId, $playerX, $playerY, '
      '${inventoryItems.length} items, ${quests.length} quests, '
      '${defeatedEnemyIds.length} defeated enemies, $coins coins, '
      '${collectedPickupIds.length} pickups, '
      '${partyMemberIds.length} party members, '
      '${solvedPuzzleIds.length} solved puzzles)';
}
