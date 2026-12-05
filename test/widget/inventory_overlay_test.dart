import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_effect.dart';
import 'package:echoes_of_logic/ui/overlays/inventory_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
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

  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: child),
  );

  bool isEnabled(WidgetTester tester, Key key) =>
      tester.widget<FilledButton>(find.byKey(key)).onPressed != null;

  testWidgets('renders the empty bag with use disabled', (tester) async {
    await tester.pumpWidget(
      wrap(
        InventoryOverlay(
          state: InventoryState(isOpen: true),
          onSelect: (_) {},
          onUse: () {},
          onClose: () {},
          onSave: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('inventory-overlay')), findsOneWidget);
    expect(find.byKey(const Key('inventory-empty-state')), findsOneWidget);
    expect(find.text('YOUR BAG IS EMPTY'), findsOneWidget);
    expect(find.text('Items you collect will appear here.'), findsOneWidget);
    expect(isEnabled(tester, const Key('inventory-use-button')), isFalse);
    expect(isEnabled(tester, const Key('inventory-close-button')), isTrue);
  });

  testWidgets('lists stacks and shows the selected item details', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        InventoryOverlay(
          state: InventoryState(
            stacks: <InventoryStack>[
              InventoryStack(item: herb, quantity: 2),
              InventoryStack(item: stone, quantity: 1),
            ],
            selectedItemId: 'herb',
            isOpen: true,
          ),
          onSelect: (_) {},
          onUse: () {},
          onClose: () {},
          onSave: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('inventory-empty-state')), findsNothing);
    expect(find.byKey(const Key('inventory-item-herb')), findsOneWidget);
    expect(find.byKey(const Key('inventory-item-stone')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('inventory-item-herb')),
        matching: find.text('x2'),
      ),
      findsOneWidget,
    );
    expect(
      find.text('A bitter leaf that closes small wounds.'),
      findsOneWidget,
    );
    expect(isEnabled(tester, const Key('inventory-use-button')), isTrue);
  });

  testWidgets('disables use for an item without an effect', (tester) async {
    await tester.pumpWidget(
      wrap(
        InventoryOverlay(
          state: InventoryState(
            stacks: <InventoryStack>[InventoryStack(item: stone, quantity: 1)],
            selectedItemId: 'stone',
            isOpen: true,
          ),
          onSelect: (_) {},
          onUse: () {},
          onClose: () {},
          onSave: () {},
        ),
      ),
    );

    expect(isEnabled(tester, const Key('inventory-use-button')), isFalse);
    expect(find.text('A plain stone.'), findsOneWidget);
  });

  testWidgets('reports selection, use and close intent', (tester) async {
    final selected = <String?>[];
    var uses = 0;
    var closes = 0;

    await tester.pumpWidget(
      wrap(
        InventoryOverlay(
          state: InventoryState(
            stacks: <InventoryStack>[
              InventoryStack(item: herb, quantity: 1),
              InventoryStack(item: stone, quantity: 1),
            ],
            selectedItemId: 'herb',
            isOpen: true,
          ),
          onSelect: selected.add,
          onUse: () => uses++,
          onClose: () => closes++,
          onSave: () {},
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('inventory-item-stone')));
    await tester.tap(find.byKey(const Key('inventory-use-button')));
    await tester.tap(find.byKey(const Key('inventory-close-button')));
    await tester.pump();

    expect(selected, <String?>['stone']);
    expect(uses, 1);
    expect(closes, 1);
  });
}
