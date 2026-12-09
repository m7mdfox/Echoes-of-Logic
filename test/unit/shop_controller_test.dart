import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_fixtures.dart';
import 'package:echoes_of_logic/features/shop/application/shop_controller.dart';
import 'package:echoes_of_logic/features/shop/domain/shop_pricing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late ShopController shop;
  late InventoryController inventory;

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    shop = container.read(shopControllerProvider.notifier);
    inventory = container.read(inventoryControllerProvider.notifier);
  });

  group('ShopController', () {
    test('opens, loads the trader greeting and closes again', () async {
      await shop.open();
      expect(container.read(shopControllerProvider).isOpen, isTrue);
      expect(container.read(shopControllerProvider).talkLines.length, 2);
      expect(
        container.read(shopControllerProvider).talkLines.first,
        contains('Tonics for the road'),
      );

      shop.close();
      expect(container.read(shopControllerProvider).isOpen, isFalse);
      expect(container.read(shopControllerProvider).view, ShopView.menu);
    });

    test('buys an affordable item and reports it', () async {
      await shop.open();
      final potion = fallbackItemById('health_potion')!;

      expect(shop.buy(potion), isTrue);

      final state = container.read(inventoryControllerProvider);
      expect(state.coins, 0);
      expect(state.stacks.single.item.id, 'health_potion');
      expect(state.stacks.single.quantity, 1);
      expect(
        container.read(shopControllerProvider).message,
        'Bought Health Potion.',
      );
    });

    test('refuses a purchase the player cannot afford', () async {
      await shop.open();
      final potion = fallbackItemById('health_potion')!;

      expect(shop.buy(potion), isTrue);
      expect(shop.buy(potion), isFalse);

      final state = container.read(inventoryControllerProvider);
      expect(state.coins, 0);
      expect(state.stacks.single.quantity, 1);
      expect(
        container.read(shopControllerProvider).message,
        'Not enough coins.',
      );
    });

    test('sells one unit at half price and updates coins and stock', () async {
      final tonic = fallbackItemById('logic_tonic')!;
      inventory.add(tonic.toInventoryItem(), quantity: 2);
      await shop.open();

      final sold = shop.sell(
        container.read(inventoryControllerProvider).stacks.single,
      );

      expect(sold, isTrue);
      final state = container.read(inventoryControllerProvider);
      expect(state.coins, 37);
      expect(state.stacks.single.quantity, 1);
      expect(
        container.read(shopControllerProvider).message,
        'Sold Logic Tonic for 7 coins.',
      );

      shop.sell(state.stacks.single);
      expect(container.read(inventoryControllerProvider).coins, 44);
      expect(container.read(inventoryControllerProvider).stacks, isEmpty);
    });

    test('reports a refused sale when the bag has nothing to sell', () async {
      await shop.open();
      final potion = fallbackItemById('health_potion')!;

      expect(
        shop.sell(InventoryStack(item: potion.toInventoryItem(), quantity: 1)),
        isFalse,
      );
      expect(
        container.read(shopControllerProvider).message,
        'Nothing to sell.',
      );
    });

    test('talk shows every greeting line and returns to the menu', () async {
      await shop.open();

      shop.talk();
      expect(container.read(shopControllerProvider).view, ShopView.talk);
      expect(
        container.read(shopControllerProvider).currentTalkLine,
        contains('Tonics for the road'),
      );

      shop.advanceTalk();
      expect(
        container.read(shopControllerProvider).currentTalkLine,
        contains('You have coins'),
      );

      shop.advanceTalk();
      expect(container.read(shopControllerProvider).view, ShopView.menu);
    });

    test('switching view clears the previous answer', () async {
      await shop.open();
      shop.buy(fallbackItemById('health_potion')!);
      expect(container.read(shopControllerProvider).message, isNotNull);

      shop.show(ShopView.sell);
      expect(container.read(shopControllerProvider).message, isNull);
    });
  });

  test('sellPriceOf halves the price and never pays less than one coin', () {
    expect(sellPriceOf(fallbackItemById('logic_tonic')!.toInventoryItem()), 7);
    expect(sellPriceOf(fallbackItemById('stamina_cell')!.toInventoryItem()), 6);
    expect(
      sellPriceOf(fallbackItemById('nias_handmade_map')!.toInventoryItem()),
      0,
    );
  });
}
