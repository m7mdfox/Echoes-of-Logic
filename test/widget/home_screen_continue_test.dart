import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/ui/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_save_repository.dart';

void main() {
  GameSaveSnapshot storedSnapshot() => GameSaveSnapshot(
    schemaVersion: 1,
    slotId: 'primary',
    regionId: 'pathmere_village_1',
    playerX: 40,
    playerY: -20,
    updatedAtUtc: DateTime.utc(2026, 12, 5, 16),
  );

  ({Widget widget, ProviderContainer container, GoRouter router}) harness(
    FakeSaveRepository repository,
  ) {
    final router = GoRouter(
      initialLocation: AppRoutes.home,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: AppRoutes.game,
          builder: (context, state) => const Scaffold(body: Text('GAME ROUTE')),
        ),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer(
      overrides: [saveRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    return (
      widget: UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
      container: container,
      router: router,
    );
  }

  testWidgets('shows only the new-game entry without a save', (tester) async {
    final setup = harness(FakeSaveRepository());

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('continue-button')), findsNothing);
    expect(find.text('ENTER PATHMERE'), findsOneWidget);
  });

  testWidgets('shows CONTINUE above ENTER PATHMERE when a save exists', (
    tester,
  ) async {
    final repository = FakeSaveRepository()
      ..slots['primary'] = storedSnapshot();
    final setup = harness(repository);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('continue-button')), findsOneWidget);
    expect(find.text('ENTER PATHMERE'), findsOneWidget);

    final continueTop = tester
        .getTopLeft(find.byKey(const Key('continue-button')))
        .dy;
    final enterTop = tester
        .getTopLeft(find.byKey(const Key('enter-pathmere-button')))
        .dy;
    expect(continueTop, lessThan(enterTop));
  });

  testWidgets('CONTINUE queues the snapshot and opens the game', (
    tester,
  ) async {
    final repository = FakeSaveRepository()
      ..slots['primary'] = storedSnapshot();
    final setup = harness(repository);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('continue-button')));
    await tester.pumpAndSettle();

    expect(setup.container.read(pendingRestoreProvider), isNotNull);
    expect(setup.container.read(pendingRestoreProvider)!.playerX, 40);
    expect(find.text('GAME ROUTE'), findsOneWidget);
  });

  testWidgets('ENTER PATHMERE clears the slot and opens the game', (
    tester,
  ) async {
    final repository = FakeSaveRepository()
      ..slots['primary'] = storedSnapshot();
    final setup = harness(repository);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('enter-pathmere-button')));
    await tester.pumpAndSettle();

    expect(repository.slots, isEmpty);
    expect(setup.container.read(pendingRestoreProvider), isNull);
    expect(find.text('GAME ROUTE'), findsOneWidget);
  });
}
