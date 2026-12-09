import 'package:echoes_of_logic/features/combat/domain/combat_engine.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_fixtures.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_definition.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_fixtures.dart';
import 'package:echoes_of_logic/ui/overlays/inventory_overlay.dart';
import 'package:echoes_of_logic/features/shop/application/shop_controller.dart';
import 'package:echoes_of_logic/ui/overlays/overworld_hud_overlay.dart';
import 'package:echoes_of_logic/ui/overlays/shop_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:echoes_of_logic/ui/widgets/battle_hud.dart';
import 'package:echoes_of_logic/ui/widgets/battle_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.dark,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('HUD exposes the hud-inventory-button key', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: 'Explore the village',
          onOpenInventory: () => taps++,
        ),
      ),
    );

    expect(find.byKey(const Key('hud-inventory-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hud-inventory-button')));
    expect(taps, 1);
  });

  testWidgets('inventory overlay shows quantities, coins and key items', (
    tester,
  ) async {
    final tonic = fallbackItemById('logic_tonic')!.toInventoryItem();
    final map = fallbackItemById('nias_handmade_map')!.toInventoryItem();
    final state = InventoryState(
      stacks: <InventoryStack>[
        InventoryStack(item: tonic, quantity: 2),
        InventoryStack(item: map, quantity: 1),
      ],
      selectedItemId: 'nias_handmade_map',
      coins: 27,
    );

    await tester.pumpWidget(
      _wrap(
        InventoryOverlay(
          state: state,
          onSelect: (_) {},
          onUse: () {},
          onClose: () {},
          onSave: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('inventory-overlay')), findsOneWidget);
    expect(find.text('27 COINS'), findsOneWidget);
    expect(find.text('x2'), findsOneWidget);
    expect(find.text('KEY'), findsOneWidget);
    expect(find.text("Nia's Handmade Map"), findsWidgets);
    expect(find.textContaining('crayon-drawn map'), findsOneWidget);
  });

  testWidgets('shop purchase deducts exact coins and blocks overspend', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                final inventory = ref.watch(inventoryControllerProvider);
                return ShopOverlay(
                  state: const ShopState(isOpen: true, view: ShopView.buy),
                  coins: inventory.coins,
                  stock: <ItemDefinition>[fallbackItemById('logic_tonic')!],
                  stacks: inventory.stacks,
                  onView: (_) {},
                  onBuy: ref
                      .read(inventoryControllerProvider.notifier)
                      .purchase,
                  onSell: (_) {},
                  onTalk: () {},
                  onAdvanceTalk: () {},
                  onClose: () {},
                );
              },
            ),
          ),
        ),
      ),
    );

    String coinsText() =>
        tester.widget<Text>(find.byKey(const Key('shop-coins'))).data!;

    expect(coinsText(), '30');
    final buy = find.byKey(const Key('shop-buy-logic_tonic'));

    await tester.tap(buy);
    await tester.pump();
    expect(coinsText(), '15');

    await tester.tap(buy);
    await tester.pump();
    expect(coinsText(), '0');
    expect(tester.widget<FilledButton>(buy).onPressed, isNull);
  });

  testWidgets('battle ITEM menu lists a usable item with its restore preview', (
    tester,
  ) async {
    final state = const CombatEngine().startEncounter(
      encounterId: 'test',
      enemy: watercooler,
      playerStats: pathmerePlayerStats,
      skills: const <CombatSkillDefinition>[],
    );
    final item = fallbackItemById('logic_tonic')!.toInventoryItem();
    String? used;

    await tester.pumpWidget(
      _wrap(
        BattleHud(
          layout: BattleLayout.compute(size: const Size(844, 390)),
          state: state,
          inventory: InventoryState(
            stacks: <InventoryStack>[InventoryStack(item: item, quantity: 2)],
          ),
          onFight: () {},
          onSkill: (_) {},
          onItem: (id) => used = id,
          onMercy: () {},
          onReturn: () {},
          onMove: (_) {},
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('battle-items-button')));
    await tester.pump();
    expect(find.text('Logic Tonic'), findsOneWidget);
    expect(find.text('+10 HP x2'), findsOneWidget);

    await tester.tap(find.text('Logic Tonic'));
    await tester.pump();
    expect(used, 'logic_tonic');
  });
}
