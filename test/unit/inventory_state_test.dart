import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_effect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final herb = InventoryItem(
    id: 'herb',
    name: 'Healing Herb',
    description: 'A bitter leaf that closes small wounds.',
    effect: RestoreHealthEffect(amount: 5),
  );
  final stone = InventoryItem(
    id: 'stone',
    name: 'Grey Stone',
    description: 'A plain stone.',
  );

  test('starts empty, closed, and without a selection', () {
    final state = InventoryState();

    expect(state.isEmpty, isTrue);
    expect(state.isOpen, isFalse);
    expect(state.selected, isNull);
    expect(state.canUseSelected, isFalse);
    expect(state.stacks, isEmpty);
  });

  test('resolves the selected stack by identity', () {
    final state = InventoryState(
      stacks: <InventoryStack>[
        InventoryStack(item: herb, quantity: 2),
        InventoryStack(item: stone, quantity: 1),
      ],
      selectedItemId: 'stone',
    );

    expect(state.selected!.item.id, 'stone');
    expect(state.selected!.quantity, 1);
    expect(state.canUseSelected, isFalse);

    final usable = state.copyWith(selectedItemId: 'herb');
    expect(usable.canUseSelected, isTrue);
  });

  test('an unknown selected identity resolves to nothing', () {
    final state = InventoryState(
      stacks: <InventoryStack>[InventoryStack(item: herb, quantity: 1)],
      selectedItemId: 'absent',
    );

    expect(state.selected, isNull);
    expect(state.canUseSelected, isFalse);
  });

  test('copyWith keeps the selection unless it is explicitly cleared', () {
    final state = InventoryState(
      stacks: <InventoryStack>[InventoryStack(item: herb, quantity: 1)],
      selectedItemId: 'herb',
    );

    expect(state.copyWith(isOpen: true).selectedItemId, 'herb');
    expect(state.copyWith(clearSelection: true).selectedItemId, isNull);
    expect(state.copyWith(selectedItemId: 'stone').selectedItemId, 'stone');
  });

  test('exposes an unmodifiable stack list', () {
    final state = InventoryState(
      stacks: <InventoryStack>[InventoryStack(item: herb, quantity: 1)],
    );

    expect(
      () => state.stacks.add(InventoryStack(item: stone, quantity: 1)),
      throwsUnsupportedError,
    );
  });
}
