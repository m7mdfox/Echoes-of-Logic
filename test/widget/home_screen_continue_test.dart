import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/ui/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_save_repository.dart';

void main() {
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
          path: AppRoutes.openingCutscene,
          builder: (context, state) =>
              const Scaffold(body: Text('OPENING CUTSCENE ROUTE')),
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

  testWidgets('shows the START GAME entry', (tester) async {
    final setup = harness(FakeSaveRepository());

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    expect(find.text('NEW GAME'), findsOneWidget);
  });

  testWidgets('NEW GAME opens the opening cutscene first', (tester) async {
    final setup = harness(FakeSaveRepository());

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.text('NEW GAME'));
    await tester.pumpAndSettle();

    expect(find.text('OPENING CUTSCENE ROUTE'), findsOneWidget);
    expect(find.text('GAME ROUTE'), findsNothing);
  });

  testWidgets('NEW GAME skips the cutscene after it already ran', (
    tester,
  ) async {
    final setup = harness(FakeSaveRepository());
    setup.container.read(openingCutsceneCompletedProvider.notifier).complete();

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.text('NEW GAME'));
    await tester.pumpAndSettle();

    expect(find.text('GAME ROUTE'), findsOneWidget);
    expect(find.text('OPENING CUTSCENE ROUTE'), findsNothing);
  });
}
