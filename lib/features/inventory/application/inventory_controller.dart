import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/commands/movement_gate.dart';
import '../domain/inventory_item.dart';
import '../domain/inventory_stack.dart';
import '../domain/item_definition.dart';
import '../domain/item_effect.dart';

/// Immutable snapshot of what the player carries and what the UI is showing.
///
/// [isOpen] is part of this state because opening the bag pauses player
/// movement, so the overlay's visibility and the pause must change together.
final class InventoryState {
  InventoryState({
    List<InventoryStack> stacks = const <InventoryStack>[],
    this.selectedItemId,
    this.isOpen = false,
    this.coins = defaultCoins,
  }) : stacks = List<InventoryStack>.unmodifiable(stacks) {
    if (coins < 0) {
      throw ArgumentError.value(coins, 'coins', 'must not be negative');
    }
  }

  static const int defaultCoins = 30;

  /// Carried stacks in acquisition order; never contains a stack twice.
  final List<InventoryStack> stacks;

  /// Identity of the inspected item, or `null` when nothing is selected.
  final String? selectedItemId;

  /// Whether the inventory overlay is open.
  final bool isOpen;

  /// Player currency. It is never negative.
  final int coins;

  bool contains(String itemId) =>
      stacks.any((stack) => stack.item.id == itemId);

  /// Whether the player carries nothing.
  bool get isEmpty => stacks.isEmpty;

  /// The inspected stack, or `null` when nothing (or something absent) is
  /// selected.
  InventoryStack? get selected {
    for (final stack in stacks) {
      if (stack.item.id == selectedItemId) {
        return stack;
      }
    }
    return null;
  }

  /// Whether the selected item can be consumed to apply its effect.
  bool get canUseSelected {
    final stack = selected;
    return stack != null && stack.item.isUsable;
  }

  /// A copy with the given fields replaced.
  ///
  /// [clearSelection] is needed because `selectedItemId: null` cannot be told
  /// apart from "leave the selection unchanged".
  InventoryState copyWith({
    List<InventoryStack>? stacks,
    String? selectedItemId,
    bool clearSelection = false,
    bool? isOpen,
    int? coins,
  }) {
    return InventoryState(
      stacks: stacks ?? this.stacks,
      selectedItemId: clearSelection
          ? null
          : (selectedItemId ?? this.selectedItemId),
      isOpen: isOpen ?? this.isOpen,
      coins: coins ?? this.coins,
    );
  }
}

/// Owns the player's inventory and the opened/closed state of its overlay.
///
/// There is no repository yet: the bag starts genuinely empty and items are
/// added only through [add], which no production caller uses until item
/// content and pickup sources are approved. Opening and closing coordinate
/// player movement through [MovementGate], so the inventory can never resume
/// movement a dialogue still holds paused.
final class InventoryController extends Notifier<InventoryState> {
  MovementGate get _gate => ref.read(movementGateProvider);

  @override
  InventoryState build() => InventoryState();

  /// Opens the inventory overlay and pauses player movement.
  void open() {
    if (state.isOpen) {
      return;
    }
    _gate.pause(this);
    state = state.copyWith(isOpen: true);
  }

  /// Closes the inventory overlay and releases its movement pause.
  void close() {
    if (!state.isOpen) {
      return;
    }
    _gate.resume(this);
    state = state.copyWith(isOpen: false);
  }

  /// Adds [quantity] units of [item], merging with an existing stack.
  ///
  /// When nothing is selected yet, the added item becomes the selection so the
  /// panel has something to show.
  void add(InventoryItem item, {int quantity = 1}) {
    if (quantity < 1) {
      throw ArgumentError.value(quantity, 'quantity', 'must be at least 1');
    }
    final updated = <InventoryStack>[...state.stacks];
    final index = updated.indexWhere((stack) => stack.item.id == item.id);
    if (index == -1) {
      updated.add(InventoryStack(item: item, quantity: quantity));
    } else {
      updated[index] = updated[index].withAdditional(quantity);
    }
    state = state.copyWith(
      stacks: updated,
      selectedItemId: state.selectedItemId ?? item.id,
    );
  }

  /// Replaces the carried stacks wholesale, used when restoring a save.
  ///
  /// Duplicate item ids are rejected so [InventoryState]'s uniqueness invariant
  /// holds. The current selection is kept when it is still carried, otherwise
  /// the first restored stack is selected (or nothing when the bag is empty).
  void replaceAll(Iterable<InventoryStack> stacks, {int? coins}) {
    final updated = List<InventoryStack>.of(stacks);
    final ids = <String>{};
    for (final stack in updated) {
      if (!ids.add(stack.item.id)) {
        throw ArgumentError.value(
          stack.item.id,
          'stacks',
          'must not contain duplicate item ids',
        );
      }
    }
    final selection = state.selectedItemId;
    final selectionSurvives = selection != null && ids.contains(selection);
    final nextSelection = selectionSurvives
        ? selection
        : (updated.isEmpty ? null : updated.first.item.id);
    state = state.copyWith(
      stacks: updated,
      selectedItemId: nextSelection,
      clearSelection: nextSelection == null,
      coins: coins,
    );
  }

  /// Clears the bag and restores the new-game coin balance.
  void reset() {
    state = InventoryState();
  }

  /// Deducts [amount] coins, or returns `false` when funds are insufficient.
  bool spendCoins(int amount) {
    if (amount < 0) {
      throw ArgumentError.value(amount, 'amount', 'must not be negative');
    }
    if (state.coins < amount) {
      return false;
    }
    state = state.copyWith(coins: state.coins - amount);
    return true;
  }

  /// Buys one [definition] when the player can afford it.
  bool purchase(ItemDefinition definition) {
    if (definition.price <= 0 || state.coins < definition.price) {
      return false;
    }
    state = state.copyWith(coins: state.coins - definition.price);
    add(definition.toInventoryItem());
    return true;
  }

  /// Sells one unit of [item] for [price] coins.
  ///
  /// Returns `false` and changes nothing when the player does not carry the
  /// item. Selling the last unit removes the stack, and a selection that no
  /// longer exists moves to the first remaining stack.
  bool sell(InventoryItem item, {required int price}) {
    if (price < 0) {
      throw ArgumentError.value(price, 'price', 'must not be negative');
    }
    final index = state.stacks.indexWhere((stack) => stack.item.id == item.id);
    if (index == -1) {
      return false;
    }
    final remaining = List<InventoryStack>.of(state.stacks);
    final reduced = remaining[index].withoutOne();
    if (reduced == null) {
      remaining.removeAt(index);
    } else {
      remaining[index] = reduced;
    }
    final stillCarried = remaining.any((stack) => stack.item.id == item.id);
    final selection = state.selectedItemId;
    final nextSelection = selection == item.id && !stillCarried
        ? (remaining.isEmpty ? null : remaining.first.item.id)
        : selection;
    state = state.copyWith(
      stacks: remaining,
      coins: state.coins + price,
      selectedItemId: nextSelection,
      clearSelection: nextSelection == null,
    );
    return true;
  }

  /// Selects the stack with [itemId], or clears the selection when `null`.
  ///
  /// Unknown identities are ignored so the panel cannot select an absent stack.
  void select(String? itemId) {
    if (itemId != null &&
        !state.stacks.any((stack) => stack.item.id == itemId)) {
      return;
    }
    state = state.copyWith(
      selectedItemId: itemId,
      clearSelection: itemId == null,
    );
  }

  /// Consumes one unit of the selected item and returns its effect.
  ///
  /// Returns `null` and changes nothing when nothing is selected or the item
  /// has no effect. Nothing applies the returned effect yet; that belongs to the
  /// future health/combat system, not to the inventory.
  ItemEffect? consumeSelected() {
    final stack = state.selected;
    if (stack == null) {
      return null;
    }
    final effect = stack.item.effect;
    if (effect == null) {
      return null;
    }

    final remaining = <InventoryStack>[];
    for (final candidate in state.stacks) {
      if (candidate.item.id != stack.item.id) {
        remaining.add(candidate);
      } else {
        final reduced = candidate.withoutOne();
        if (reduced != null) {
          remaining.add(reduced);
        }
      }
    }

    final stillCarried = remaining.any(
      (candidate) => candidate.item.id == stack.item.id,
    );
    final nextSelection = stillCarried
        ? stack.item.id
        : (remaining.isEmpty ? null : remaining.first.item.id);

    state = state.copyWith(
      stacks: remaining,
      selectedItemId: nextSelection,
      clearSelection: nextSelection == null,
    );
    return effect;
  }
}

final inventoryControllerProvider =
    NotifierProvider<InventoryController, InventoryState>(
      InventoryController.new,
    );
