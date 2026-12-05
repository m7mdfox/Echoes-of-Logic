import 'package:echoes_of_logic/app/app.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('boots to the home screen with the phase milestone', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: EchoesOfLogicApp()));
    await tester.pumpAndSettle();

    expect(find.text('ECHOES OF LOGIC'), findsOneWidget);
    expect(find.text('A 2D top-down pixel-art RPG'), findsOneWidget);
    expect(find.text(AppConstants.phaseLabel), findsOneWidget);
    expect(find.text('ENTER PATHMERE'), findsOneWidget);
    expect(
      find.text(
        'Explore Pathmere Village and uncover the secrets of the '
        'World of Computing.',
      ),
      findsOneWidget,
    );
    expect(find.text('OPEN ENGINE SHELL'), findsNothing);
    expect(find.text('No gameplay implemented yet'), findsNothing);
  });
}
