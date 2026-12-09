import 'package:echoes_of_logic/ui/overlays/overworld_hud_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: Align(alignment: Alignment.topRight, child: child),
    ),
  );

  testWidgets('shows the region and objective together', (tester) async {
    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: 'Explore the village',
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('overworld-hud')), findsOneWidget);
    expect(find.byKey(const Key('hud-objective')), findsOneWidget);
    expect(find.text('Pathmere — Explore the village'), findsOneWidget);
    expect(find.byKey(const Key('hud-inventory-button')), findsOneWidget);
    expect(find.text('INVENTORY'), findsOneWidget);
  });

  testWidgets('shows whichever label is authored alone', (tester) async {
    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: null,
          objectiveLabel: 'Explore the village',
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.text('Explore the village'), findsOneWidget);

    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: null,
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.text('Pathmere'), findsOneWidget);
  });

  testWidgets('hides only the pill when no labels are authored', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: null,
          objectiveLabel: null,
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('overworld-hud')), findsOneWidget);
    expect(find.byKey(const Key('hud-objective')), findsNothing);
    expect(find.byKey(const Key('hud-inventory-button')), findsOneWidget);
  });

  testWidgets('prefers the active quest objective over the authored one', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: 'Explore the village',
          activeObjectiveLabel: 'Read the welcome sign',
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.text('Pathmere — Read the welcome sign'), findsOneWidget);
    expect(find.text('Pathmere — Explore the village'), findsNothing);
  });

  testWidgets('falls back to the authored objective without an active one', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: 'Explore the village',
          activeObjectiveLabel: null,
          onOpenInventory: () {},
        ),
      ),
    );

    expect(find.text('Pathmere — Explore the village'), findsOneWidget);
  });

  testWidgets('reports inventory taps', (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      wrap(
        OverworldHudOverlay(
          displayName: 'Pathmere',
          objectiveLabel: 'Explore the village',
          onOpenInventory: () => taps++,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('hud-inventory-button')));
    await tester.pump();

    expect(taps, 1);
  });
}
