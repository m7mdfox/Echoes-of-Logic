import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/commands/movement_gate.dart';
import '../../inventory/application/inventory_controller.dart';
import '../../inventory/domain/inventory_stack.dart';
import '../../inventory/domain/item_definition.dart';
import '../domain/shop_pricing.dart';

/// Which part of the shop the player is looking at.
enum ShopView { menu, buy, sell, talk }

/// Immutable snapshot of the open shop.
///
/// [message] is the shopkeeper's last answer (a purchase, a sale or a refusal).
/// It is cleared whenever the player changes view, so stale feedback never sits
/// under a new list.
final class ShopState {
  const ShopState({
    this.isOpen = false,
    this.view = ShopView.menu,
    this.selectedIndex = 0,
    this.message,
    this.talkLines = const <String>[],
    this.talkIndex = 0,
  });

  final bool isOpen;
  final ShopView view;
  final int selectedIndex;
  final String? message;

  /// The shopkeeper's greeting lines, loaded from authored dialogue.
  final List<String> talkLines;

  final int talkIndex;

  /// The line the shopkeeper is saying, or an empty string before it loads.
  String get currentTalkLine {
    if (talkLines.isEmpty) {
      return '';
    }
    final index = talkIndex.clamp(0, talkLines.length - 1);
    return talkLines[index];
  }

  bool get isLastTalkLine => talkIndex >= talkLines.length - 1;

  ShopState copyWith({
    bool? isOpen,
    ShopView? view,
    int? selectedIndex,
    String? message,
    bool clearMessage = false,
    List<String>? talkLines,
    int? talkIndex,
  }) {
    return ShopState(
      isOpen: isOpen ?? this.isOpen,
      view: view ?? this.view,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      message: clearMessage ? null : (message ?? this.message),
      talkLines: talkLines ?? this.talkLines,
      talkIndex: talkIndex ?? this.talkIndex,
    );
  }
}

/// Owns the open shop, its current view and the shopkeeper's answers.
///
/// The controller is the only place that changes the shop: the overlay reports
/// intent, and purchases and sales go through [InventoryController], so coins
/// and stacks can never drift from what the shop shows. Opening and closing
/// coordinate player movement through [MovementGate].
final class ShopController extends Notifier<ShopState> {
  static const String greetingDialogueId = 'pathmere_trader_intro';

  MovementGate get _gate => ref.read(movementGateProvider);

  @override
  ShopState build() => const ShopState();

  /// Opens the shop, pauses movement and loads the shopkeeper's greeting.
  Future<void> open() async {
    if (state.isOpen) {
      return;
    }
    _gate.pause(this);
    state = const ShopState(isOpen: true);
    await _loadTalk();
  }

  Future<void> _loadTalk() async {
    try {
      final sequence = await ref
          .read(dialogueRepositoryProvider)
          .loadDialogue(greetingDialogueId);
      if (!state.isOpen) {
        return;
      }
      state = state.copyWith(talkLines: sequence.lines);
    } catch (_) {
      // The shop still works without its greeting; the panel shows a fallback.
    }
  }

  /// Closes the shop and releases its movement pause.
  void close() {
    if (!state.isOpen) {
      return;
    }
    _gate.resume(this);
    state = const ShopState();
  }

  /// Switches to [view] and clears the previous answer.
  void show(ShopView view) {
    if (!state.isOpen) {
      return;
    }
    state = state.copyWith(view: view, selectedIndex: 0, clearMessage: true);
  }

  /// Selects the row at [index] in the current list.
  void select(int index) {
    if (!state.isOpen || index < 0) {
      return;
    }
    state = state.copyWith(selectedIndex: index);
  }

  /// Buys one [item] when the player can afford it.
  bool buy(ItemDefinition item) {
    if (!state.isOpen) {
      return false;
    }
    final bought = ref
        .read(inventoryControllerProvider.notifier)
        .purchase(item);
    state = state.copyWith(
      message: bought ? 'Bought ${item.name}.' : 'Not enough coins.',
    );
    return bought;
  }

  /// Sells one unit of [stack] for its sell price.
  bool sell(InventoryStack stack) {
    if (!state.isOpen) {
      return false;
    }
    final price = sellPriceOf(stack.item);
    final sold = ref
        .read(inventoryControllerProvider.notifier)
        .sell(stack.item, price: price);
    state = state.copyWith(
      message: sold
          ? 'Sold ${stack.item.name} for $price coins.'
          : 'Nothing to sell.',
    );
    return sold;
  }

  /// Starts the shopkeeper's greeting from the first line.
  void talk() {
    if (!state.isOpen) {
      return;
    }
    state = state.copyWith(
      view: ShopView.talk,
      talkIndex: 0,
      clearMessage: true,
    );
  }

  /// Advances the greeting, returning to the menu after the last line.
  void advanceTalk() {
    if (!state.isOpen || state.view != ShopView.talk) {
      return;
    }
    if (state.talkLines.isEmpty || state.isLastTalkLine) {
      show(ShopView.menu);
      return;
    }
    state = state.copyWith(talkIndex: state.talkIndex + 1);
  }
}

final shopControllerProvider = NotifierProvider<ShopController, ShopState>(
  ShopController.new,
);
