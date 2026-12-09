import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/features/settings/application/settings_controller.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:echoes_of_logic/ui/overlays/debug_qa_overlay.dart';
import 'package:echoes_of_logic/ui/overlays/dialogue_overlay.dart';
import 'package:echoes_of_logic/ui/overlays/settings_overlay.dart';
import 'package:echoes_of_logic/ui/screens/battle_screen.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:echoes_of_logic/ui/widgets/attack_telegraph.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/battle_test_support.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.dark,
  home: Scaffold(body: child),
);

GoRouter _battleRouter() => GoRouter(
  initialLocation: '/host',
  routes: <RouteBase>[
    GoRoute(
      path: '/host',
      builder: (context, state) => Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => context.push(AppRoutes.battle),
            child: const Text('OPEN'),
          ),
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.battle,
      builder: (context, state) => const BattleScreen(),
    ),
  ],
);

void main() {
  testWidgets('telegraph shows for 0.5 seconds before projectiles', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(
      _wrap(AttackTelegraph(onComplete: () => completed++)),
    );

    expect(find.byKey(const Key('enemy-attack-telegraph')), findsOneWidget);
    expect(find.text('INCOMING ATTACK!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 499));
    expect(find.byKey(const Key('enemy-attack-telegraph')), findsOneWidget);
    expect(completed, 0);

    await tester.pump(const Duration(milliseconds: 1));
    expect(completed, 1);
  });

  testWidgets('settings changes font scale and remaps the interact key', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrap(SettingsOverlay(onClose: () {})),
      ),
    );

    await tester.tap(find.text('XL'));
    await tester.pump();
    expect(container.read(settingsControllerProvider).dialogueFontScale, 1.35);

    await tester.tap(find.byKey(const Key('settings-binding-interact')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    await tester.pump();
    expect(
      container.read(settingsControllerProvider).interactKey,
      LogicalKeyboardKey.keyQ,
    );
  });

  testWidgets('dialogue overlay applies the selected font scale', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
        .read(settingsControllerProvider.notifier)
        .setDialogueFontScale(1.35);
    final sequence = DialogueSequence(
      id: 'test',
      speaker: 'Aster',
      lines: const <String>['A readable line.'],
    );
    final state = AsyncData<DialogueSession?>(
      DialogueSession(sequence: sequence, lineIndex: 0),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _wrap(
          DialogueOverlay(state: state, onAdvance: () {}, onClose: () {}),
        ),
      ),
    );

    final line = tester.widget<Text>(
      find.byKey(const Key('dialogue-current-line')),
    );
    expect(line.style?.fontSize, closeTo(21.6, 0.001));
  });

  testWidgets(
    'debug QA console runs commands, toggles invincibility and warps',
    (tester) async {
      String? command;
      String? warped;
      var invincible = false;

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => DebugQaOverlay(
              invincible: invincible,
              message: null,
              onToggleInvincible: (value) => setState(() => invincible = value),
              onRun: (value) => command = value,
              onWarp: (value) => warped = value,
              onClose: () {},
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('debug-qa-input')),
        '/give logic_tonic',
      );
      await tester.tap(find.byKey(const Key('debug-qa-run')));
      expect(command, '/give logic_tonic');

      await tester.tap(find.byKey(const Key('debug-invincibility-toggle')));
      await tester.pump();
      expect(invincible, isTrue);

      await tester.tap(find.byKey(const Key('debug-warp-pathmere_village_2')));
      expect(warped, 'pathmere_village_2');
    },
  );

  testWidgets('first battle shows the mercy tutorial and attack telegraph', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        battleSoundtrackProvider.overrideWithValue(
          BattleSoundtrack(player: RecordingLoopingTrackPlayer()),
        ),
        battleSequenceLoaderProvider.overrideWithValue(
          PendingBattleSequenceLoader(),
        ),
        characterAnimationResourcesLoaderProvider.overrideWithValue(
          PendingCharacterAnimationResourcesLoader(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = _battleRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('battle-mercy-tutorial')), findsOneWidget);
    await tester.tap(find.byKey(const Key('battle-mercy-tutorial-close')));
    await tester.pump();
    expect(find.byKey(const Key('battle-mercy-tutorial')), findsNothing);

    await tester.tap(find.byKey(const Key('battle-fight-button')));
    await tester.pump();
    expect(find.byKey(const Key('enemy-attack-telegraph')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 499));
    expect(find.byKey(const Key('enemy-attack-telegraph')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byKey(const Key('enemy-attack-telegraph')), findsNothing);
  });
}
