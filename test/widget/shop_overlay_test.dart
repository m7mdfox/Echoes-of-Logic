import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_definition.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_fixtures.dart';
import 'package:echoes_of_logic/features/shop/application/shop_controller.dart';
import 'package:echoes_of_logic/ui/overlays/shop_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ShopState _state({
  ShopView view = ShopView.menu,
  String? message,
  List<String> talkLines = const <String>[],
  int talkIndex = 0,
}) {
  return ShopState(
    isOpen: true,
    view: view,
    message: message,
    talkLines: talkLines,
    talkIndex: talkIndex,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget overlay, {
  Size size = const Size(844, 390),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: overlay),
    ),
  );
  await tester.pump();
}

ShopOverlay _overlay({
  required ShopState state,
  int coins = 30,
  ValueChanged<ShopView>? onView,
  ValueChanged<ItemDefinition>? onBuy,
  ValueChanged<InventoryStack>? onSell,
  VoidCallback? onTalk,
  VoidCallback? onAdvanceTalk,
  VoidCallback? onClose,
  List<InventoryStack> stacks = const <InventoryStack>[],
}) {
  return ShopOverlay(
    state: state,
    coins: coins,
    stock: fallbackItemDefinitions
        .where((item) => item.price > 0)
        .toList(growable: false),
    stacks: stacks,
    onView: onView ?? (_) {},
    onBuy: onBuy ?? (_) {},
    onSell: onSell ?? (_) {},
    onTalk: onTalk ?? () {},
    onAdvanceTalk: onAdvanceTalk ?? () {},
    onClose: onClose ?? () {},
  );
}

void main() {
  testWidgets('shows the shopkeeper, coins and the four entries', (
    tester,
  ) async {
    await _pump(tester, _overlay(state: _state()));

    expect(find.byKey(const Key('shop-overlay')), findsOneWidget);
    expect(find.byKey(const Key('shop-dialogue')), findsOneWidget);
    expect(find.textContaining('Welcome, traveller'), findsOneWidget);
    expect(find.byKey(const Key('shop-coins')), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.byKey(const Key('shop-buy-tab')), findsOneWidget);
    expect(find.byKey(const Key('shop-sell-tab')), findsOneWidget);
    expect(find.byKey(const Key('shop-talk-tab')), findsOneWidget);
    expect(find.byKey(const Key('shop-exit-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('entries report the view they want', (tester) async {
    final views = <ShopView>[];
    var talk = false;
    var closed = false;
    await _pump(
      tester,
      _overlay(
        state: _state(),
        onView: views.add,
        onTalk: () => talk = true,
        onClose: () => closed = true,
      ),
    );

    await tester.tap(find.byKey(const Key('shop-buy-tab')));
    await tester.tap(find.byKey(const Key('shop-sell-tab')));
    await tester.tap(find.byKey(const Key('shop-talk-tab')));
    await tester.tap(find.byKey(const Key('shop-exit-button')));
    await tester.pump();

    expect(views, <ShopView>[ShopView.buy, ShopView.sell]);
    expect(talk, isTrue);
    expect(closed, isTrue);
  });

  testWidgets('buy list shows name, description and price and buys', (
    tester,
  ) async {
    final bought = <ItemDefinition>[];
    await _pump(
      tester,
      _overlay(
        state: _state(view: ShopView.buy),
        onBuy: bought.add,
      ),
    );

    expect(find.byKey(const Key('shop-item-health_potion')), findsOneWidget);
    expect(
      find.textContaining('restores 25 HP', findRichText: true),
      findsWidgets,
    );
    expect(find.text('30'), findsWidgets);

    final buyButton = find.byKey(const Key('shop-buy-health_potion'));
    await tester.ensureVisible(buyButton);
    await tester.pump();
    await tester.tap(buyButton);
    await tester.pump();

    expect(bought.single.id, 'health_potion');
  });

  testWidgets('a purchase the player cannot afford is disabled', (
    tester,
  ) async {
    final bought = <ItemDefinition>[];
    await _pump(
      tester,
      _overlay(
        state: _state(view: ShopView.buy),
        coins: 5,
        onBuy: bought.add,
      ),
    );

    final button = tester.widget<FilledButton>(
      find.byKey(const Key('shop-buy-health_potion')),
    );
    expect(button.onPressed, isNull);

    expect(bought, isEmpty);
  });

  testWidgets('sell list shows the bag and reports a sale', (tester) async {
    final stack = InventoryStack(
      item: fallbackItemById('logic_tonic')!.toInventoryItem(),
      quantity: 2,
    );
    InventoryStack? sold;
    await _pump(
      tester,
      _overlay(
        state: _state(view: ShopView.sell),
        stacks: <InventoryStack>[stack],
        onSell: (value) => sold = value,
      ),
    );

    expect(find.byKey(const Key('shop-sell-row-logic_tonic')), findsOneWidget);
    expect(find.textContaining('x2'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shop-sell-logic_tonic')));
    await tester.pump();

    expect(sold?.item.id, 'logic_tonic');
  });

  testWidgets('sell list explains an empty bag', (tester) async {
    await _pump(tester, _overlay(state: _state(view: ShopView.sell)));

    expect(find.byKey(const Key('shop-sell-empty')), findsOneWidget);
    expect(find.text('Nothing to sell.'), findsOneWidget);
  });

  testWidgets('talk shows the keeper line and advances', (tester) async {
    var advanced = false;
    await _pump(
      tester,
      _overlay(
        state: _state(
          view: ShopView.talk,
          talkLines: <String>['Tonics for the road.', 'Let us trade.'],
        ),
        onAdvanceTalk: () => advanced = true,
      ),
    );

    expect(find.text('Tonics for the road.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('shop-talk-next')));
    await tester.pump();
    expect(advanced, isTrue);
  });

  testWidgets('fits a small landscape phone without overflow', (tester) async {
    await _pump(
      tester,
      _overlay(state: _state(view: ShopView.buy), coins: 30),
      size: const Size(640, 360),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a wide landscape phone without overflow', (tester) async {
    await _pump(
      tester,
      _overlay(state: _state(view: ShopView.sell), coins: 30),
      size: const Size(844, 390),
    );

    expect(tester.takeException(), isNull);
  });
}
