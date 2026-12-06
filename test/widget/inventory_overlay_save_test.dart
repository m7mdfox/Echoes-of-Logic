import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/ui/overlays/inventory_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(body: child),
  );

  InventoryOverlay overlay({
    SaveStatus status = const SaveStatus(),
    VoidCallback? onSave,
  }) {
    return InventoryOverlay(
      state: InventoryState(isOpen: true),
      onSelect: (_) {},
      onUse: () {},
      onClose: () {},
      onSave: onSave ?? () {},
      saveStatus: status,
    );
  }

  testWidgets('SAVE reports taps', (tester) async {
    var saves = 0;

    await tester.pumpWidget(wrap(overlay(onSave: () => saves++)));

    await tester.tap(find.byKey(const Key('inventory-save-button')));
    await tester.pump();

    expect(saves, 1);
  });

  testWidgets('shows SAVED after a successful save', (tester) async {
    await tester.pumpWidget(
      wrap(
        overlay(
          status: SaveStatus(
            phase: SavePhase.saved,
            savedAtUtc: DateTime.utc(2026, 12, 5),
          ),
        ),
      ),
    );

    expect(find.text('SAVED'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('inventory-save-button')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('shows the failure message', (tester) async {
    await tester.pumpWidget(
      wrap(
        overlay(
          status: const SaveStatus(
            phase: SavePhase.failed,
            message: 'disk full',
          ),
        ),
      ),
    );

    expect(find.text('disk full'), findsOneWidget);
  });

  testWidgets('disables SAVE while saving', (tester) async {
    await tester.pumpWidget(
      wrap(overlay(status: const SaveStatus(phase: SavePhase.saving))),
    );

    expect(find.text('SAVING…'), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('inventory-save-button')))
          .onPressed,
      isNull,
    );
  });
}
