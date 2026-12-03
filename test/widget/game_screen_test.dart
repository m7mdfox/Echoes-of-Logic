import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/world/temporary_background.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('hosts the Flame engine and reports readiness', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: GameScreen())),
    );

    // Let the game widget mount and the engine finish onLoad.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    final gameWidget = tester.widget<GameWidget<EchoesGame>>(
      find.byType(GameWidget<EchoesGame>),
    );
    expect(
      gameWidget.game!.children.whereType<TemporaryBackground>(),
      hasLength(1),
    );

    expect(find.text('ENGINE READY'), findsOneWidget);
    expect(find.text('STARTING ENGINE'), findsNothing);

    // Unmount so the Flame game is detached before the test ends.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
