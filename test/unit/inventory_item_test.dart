import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_effect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  InventoryItem item({String id = 'herb', ItemEffect? effect}) => InventoryItem(
    id: id,
    name: 'Healing Herb',
    description: 'A bitter leaf that closes small wounds.',
    effect: effect,
  );

  group('InventoryItem', () {
    test('rejects blank identity and copy', () {
      expect(
        () => InventoryItem(id: '  ', name: 'Name', description: 'Text'),
        throwsArgumentError,
      );
      expect(
        () => InventoryItem(id: 'id', name: '', description: 'Text'),
        throwsArgumentError,
      );
      expect(
        () => InventoryItem(id: 'id', name: 'Name', description: ' '),
        throwsArgumentError,
      );
    });

    test('is usable only when it has an effect', () {
      expect(item().isUsable, isFalse);
      expect(item(effect: RestoreHealthEffect(amount: 5)).isUsable, isTrue);
    });

    test('compares by value', () {
      expect(item(), item());
      expect(item().hashCode, item().hashCode);
      expect(item(), isNot(item(id: 'other')));
      expect(item(), isNot(item(effect: RestoreHealthEffect(amount: 5))));
    });
  });

  group('RestoreHealthEffect', () {
    test('rejects a non-positive amount', () {
      expect(() => RestoreHealthEffect(amount: 0), throwsArgumentError);
      expect(() => RestoreHealthEffect(amount: -1), throwsArgumentError);
    });

    test('compares by amount', () {
      expect(RestoreHealthEffect(amount: 5), RestoreHealthEffect(amount: 5));
      expect(
        RestoreHealthEffect(amount: 5),
        isNot(RestoreHealthEffect(amount: 6)),
      );
    });
  });

  group('InventoryStack', () {
    test('rejects a quantity below one', () {
      expect(
        () => InventoryStack(item: item(), quantity: 0),
        throwsArgumentError,
      );
    });

    test('adds units and drops when the last unit is removed', () {
      final stack = InventoryStack(item: item(), quantity: 2);

      expect(stack.withAdditional(3).quantity, 5);
      expect(stack.withoutOne()!.quantity, 1);
      expect(InventoryStack(item: item(), quantity: 1).withoutOne(), isNull);
    });

    test('compares by item identity and quantity', () {
      expect(
        InventoryStack(item: item(), quantity: 2),
        InventoryStack(item: item(), quantity: 2),
      );
      expect(
        InventoryStack(item: item(), quantity: 2),
        isNot(InventoryStack(item: item(), quantity: 3)),
      );
    });
  });
}
