import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_emotion.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_line.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/ui/overlays/dialogue_overlay.dart';
import 'package:echoes_of_logic/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.dark,
  home: Scaffold(body: child),
);

Widget _host({
  required DialogueSequence sequence,
  required int lineIndex,
  VoidCallback? onAdvance,
}) {
  return ProviderScope(
    child: _wrap(
      DialogueOverlay(
        state: AsyncData<DialogueSession?>(
          DialogueSession(sequence: sequence, lineIndex: lineIndex),
        ),
        onAdvance: onAdvance ?? () {},
        onClose: () {},
      ),
    ),
  );
}

String? _portraitAsset(WidgetTester tester) {
  final finder = find.byKey(const Key('dialogue-portrait-image'));
  if (finder.evaluate().isEmpty) {
    return null;
  }
  final image = tester.widget<Image>(finder);
  return (image.image as AssetImage).assetName;
}

void main() {
  setUp(() {
    // Landscape phone viewport, the game's design target.
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.implicitView!.physicalSize = const Size(
      844,
      390,
    );
    binding.platformDispatcher.implicitView!.devicePixelRatio = 1;
  });

  testWidgets(
    'shows the speaking character portrait with the authored emotion',
    (tester) async {
      final sequence = DialogueSequence.script(
        id: 'portrait_test',
        lines: <DialogueLine>[
          DialogueLine(
            text: 'Hi! You must be the newcomer.',
            speaker: 'Nia',
            emotion: DialogueEmotion.happy,
          ),
        ],
      );

      await tester.pumpWidget(_host(sequence: sequence, lineIndex: 0));
      await tester.pump();

      expect(find.byKey(const Key('dialogue-portrait')), findsOneWidget);
      expect(
        _portraitAsset(tester),
        'assets/images/characters/nia/animation/Dialogue sprites/happy.png',
      );
      final image = tester.widget<Image>(
        find.byKey(const Key('dialogue-portrait-image')),
      );
      expect(image.fit, BoxFit.fill);
      expect(image.filterQuality, FilterQuality.none);
      expect(image.isAntiAlias, isFalse);
      expect(
        tester.getSize(find.byKey(const Key('dialogue-portrait'))),
        const Size(98, 98),
      );
      expect(find.text('Nia'), findsOneWidget);
    },
  );

  testWidgets('switches portrait and speaker when another character talks', (
    tester,
  ) async {
    final sequence = DialogueSequence.script(
      id: 'portrait_test',
      lines: <DialogueLine>[
        DialogueLine(
          text: 'I live with Aster.',
          speaker: 'Nia',
          emotion: DialogueEmotion.neutral,
        ),
        DialogueLine(
          text: 'The network is corrupted.',
          speaker: 'Turin',
          emotion: DialogueEmotion.worried,
        ),
      ],
    );

    await tester.pumpWidget(_host(sequence: sequence, lineIndex: 0));
    await tester.pumpAndSettle();
    expect(
      _portraitAsset(tester),
      'assets/images/characters/nia/animation/Dialogue sprites/normal.png',
    );

    await tester.pumpWidget(_host(sequence: sequence, lineIndex: 1));
    await tester.pumpAndSettle();

    expect(
      _portraitAsset(tester),
      'assets/images/characters/turin/animations/portraits/worried.png',
    );
    expect(
      tester.getSize(find.byKey(const Key('dialogue-portrait'))),
      const Size(106, 100),
    );
    expect(find.text('Turin'), findsOneWidget);
    expect(find.text('Nia'), findsNothing);
  });

  testWidgets(
    'changes emotion on the same speaker without changing portrait owner',
    (tester) async {
      final sequence = DialogueSequence.script(
        id: 'portrait_test',
        lines: <DialogueLine>[
          DialogueLine(
            text: 'A plain line.',
            speaker: 'Aster',
            emotion: DialogueEmotion.neutral,
          ),
          DialogueLine(
            text: 'Ah! I see it now.',
            speaker: 'Aster',
            emotion: DialogueEmotion.surprised,
          ),
        ],
      );

      await tester.pumpWidget(_host(sequence: sequence, lineIndex: 0));
      await tester.pumpAndSettle();
      expect(
        _portraitAsset(tester),
        'assets/images/characters/aster/animation/Dialogue sprites/neutral.png',
      );

      await tester.pumpWidget(_host(sequence: sequence, lineIndex: 1));
      await tester.pumpAndSettle();
      expect(
        _portraitAsset(tester),
        'assets/images/characters/aster/animation/Dialogue sprites/open_mouth.png',
      );
      expect(
        tester.getSize(find.byKey(const Key('dialogue-portrait'))),
        const Size(97, 98),
      );
    },
  );

  testWidgets('hides the portrait when the speaker has no portrait art', (
    tester,
  ) async {
    final sequence = DialogueSequence(
      id: 'portrait_test',
      speaker: 'Welcome Sign',
      lines: <String>['Welcome to Pathmere Village, traveller.'],
    );

    await tester.pumpWidget(_host(sequence: sequence, lineIndex: 0));
    await tester.pump();

    expect(find.byKey(const Key('dialogue-portrait')), findsNothing);
    expect(find.text('Welcome Sign'), findsOneWidget);
    expect(
      find.text('Welcome to Pathmere Village, traveller.'),
      findsOneWidget,
    );
  });

  testWidgets('reads a portrait emotion from the words when none is authored', (
    tester,
  ) async {
    final sequence = DialogueSequence(
      id: 'portrait_test',
      speaker: 'Nia',
      lines: <String>['Hi! You must be the newcomer.'],
    );

    await tester.pumpWidget(_host(sequence: sequence, lineIndex: 0));
    await tester.pump();

    expect(
      _portraitAsset(tester),
      'assets/images/characters/nia/animation/Dialogue sprites/happy.png',
    );
  });
}
