import 'package:echoes_of_logic/app/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('boots to the foundation home screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: EchoesOfLogicApp()));
    await tester.pumpAndSettle();

    expect(find.text('ECHOES OF LOGIC'), findsOneWidget);
    expect(find.text('A 2D top-down pixel-art RPG'), findsOneWidget);
    expect(find.text('OPEN ENGINE SHELL'), findsOneWidget);
    expect(find.text('No gameplay implemented yet'), findsOneWidget);
  });
}
