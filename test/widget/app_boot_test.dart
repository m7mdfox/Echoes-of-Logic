import 'package:echoes_of_logic/app/app.dart';
import 'package:echoes_of_logic/ui/widgets/opening_sequence.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('plays the opening sequence and reveals the main menu', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: EchoesOfLogicApp()));
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.text('Made by:'), findsOneWidget);
    expect(find.textContaining('Mohammed Mostafa'), findsOneWidget);

    // The soundtrack is started as the app launches, so the provider is live.
    expect(find.byType(OpeningSequence), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1800));
    expect(find.text('Inspired by:'), findsOneWidget);
    expect(find.text('By Toby Fox'), findsOneWidget);
    expect(find.text('Made by:'), findsNothing);

    await tester.pump(const Duration(milliseconds: 2600));
    expect(find.byKey(OpeningSequence.oneshotKey), findsOneWidget);
    expect(find.text('Inspired by:'), findsNothing);

    await tester.pumpAndSettle();

    expect(find.byType(OpeningSequence), findsNothing);
    expect(find.text('ECHOES OF LOGIC'), findsOneWidget);
    expect(find.text('START GAME'), findsOneWidget);
  });
}
