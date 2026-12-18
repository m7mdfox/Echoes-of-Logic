import 'dart:io';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_repository.dart';
import 'package:echoes_of_logic/ui/overlays/puzzle_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StaticPuzzleRepository implements PuzzleRepository {
  _StaticPuzzleRepository(this.puzzles);

  final List<PuzzleDefinition> puzzles;

  @override
  Future<List<PuzzleDefinition>> loadPuzzles() async => puzzles;
}

String _textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data ?? '';

Future<void> _tapBoardCell(WidgetTester tester, int row, int col) async {
  final rect = tester.getRect(find.byKey(const Key('puzzle-board')));
  final cellWidth = rect.width / 7;
  final cellHeight = rect.height / 4;
  await tester.tapAt(
    Offset(
      rect.left + (col + 0.5) * cellWidth,
      rect.top + (row + 0.5) * cellHeight,
    ),
  );
  await tester.pump();
}

Future<void> _placeWithRotation(
  WidgetTester tester,
  int row,
  int col,
  int rotation,
) async {
  for (var i = 0; i <= rotation; i++) {
    await _tapBoardCell(tester, row, col);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders the grid, edits pieces and verifies solved feedback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final source = File(
      'assets/game_data/puzzles/pathmere_navigation_station.json',
    ).readAsStringSync();
    final puzzles = const PuzzleDefinitionJsonCodec().decode(source);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          puzzleRepositoryProvider.overrideWithValue(
            _StaticPuzzleRepository(puzzles),
          ),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, child) {
              final state = ref.watch(puzzleControllerProvider);
              final controller = ref.read(puzzleControllerProvider.notifier);
              return Scaffold(
                body: state.isOpen
                    ? PuzzleOverlay(
                        state: state,
                        onSubmit: controller.submit,
                        onReset: controller.resetInputs,
                        onClose: controller.close,
                      )
                    : const SizedBox.shrink(),
              );
            },
          ),
        ),
      ),
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
      listen: false,
    );
    await container
        .read(puzzleControllerProvider.notifier)
        .open('pathmere_navigation_station');
    await tester.pump();

    expect(find.byKey(const Key('puzzle-overlay')), findsOneWidget);
    expect(_textOf(tester, 'puzzle-title'), 'PATHMERE NAVIGATION STATION');
    expect(_textOf(tester, 'puzzle-actual-signal'), 'ACTUAL SIGNAL 2');
    expect(_textOf(tester, 'puzzle-target-signal'), 'TARGET SIGNAL 4');
    expect(find.byKey(const Key('puzzle-signal-bar')), findsOneWidget);
    expect(find.byKey(const Key('puzzle-board')), findsOneWidget);
    expect(_textOf(tester, 'puzzle-inventory-count-straight'), 'x2');
    expect(_textOf(tester, 'puzzle-inventory-count-corner'), 'x7');

    // Submit an empty board: the circuit is not connected.
    await tester.tap(find.byKey(const Key('puzzle-submit-button')));
    await tester.pump();
    expect(
      _textOf(tester, 'puzzle-feedback'),
      'SIGNAL MISMATCH — ROUTE THE CABLE TO THE TARGET',
    );
    expect(container.read(puzzleControllerProvider).solvedPuzzleIds, isEmpty);

    // Place a straight piece, rotate it with ROTATE, then remove it.
    await _tapBoardCell(tester, 1, 1);
    expect(_textOf(tester, 'puzzle-inventory-count-straight'), 'x1');
    await tester.tap(find.byKey(const Key('puzzle-rotate-button')));
    await tester.pump();
    expect(
      container
          .read(puzzleControllerProvider)
          .placedPieces[(1, 1)]
          ?.rotationQuarterTurns,
      1,
    );
    await tester.tap(find.byKey(const Key('puzzle-remove-button')));
    await tester.pump();
    expect(container.read(puzzleControllerProvider).placedPieces, isEmpty);
    expect(_textOf(tester, 'puzzle-inventory-count-straight'), 'x2');

    // Solve the real puzzle: 7 corners and 2 straights at their rotations.
    await tester.tap(find.byKey(const Key('puzzle-inventory-corner')));
    await tester.pump();
    await _placeWithRotation(tester, 1, 1, 2);
    await _placeWithRotation(tester, 2, 1, 0);
    await _placeWithRotation(tester, 2, 3, 3);
    await _placeWithRotation(tester, 0, 3, 1);
    await _placeWithRotation(tester, 0, 5, 2);
    await _placeWithRotation(tester, 2, 5, 0);
    await _placeWithRotation(tester, 2, 6, 3);

    await tester.tap(find.byKey(const Key('puzzle-inventory-straight')));
    await tester.pump();
    await _placeWithRotation(tester, 2, 2, 1);
    await _placeWithRotation(tester, 0, 4, 1);

    final placed = container.read(puzzleControllerProvider).placedPieces;
    expect(
      placed[(2, 2)],
      PlacedPiece(type: CircuitPieceType.straight, rotationQuarterTurns: 1),
    );
    expect(_textOf(tester, 'puzzle-inventory-count-corner'), 'x0');
    expect(_textOf(tester, 'puzzle-inventory-count-straight'), 'x0');
    expect(_textOf(tester, 'puzzle-actual-signal'), 'ACTUAL SIGNAL 4');
    expect(
      _textOf(tester, 'puzzle-feedback'),
      'CIRCUIT COMPLETE — TEST CIRCUIT TO CONFIRM',
    );

    await tester.tap(find.byKey(const Key('puzzle-submit-button')));
    await tester.pump();
    expect(
      _textOf(tester, 'puzzle-feedback'),
      'CIRCUIT RESTORED — SIGNAL CALIBRATED',
    );
    expect(container.read(puzzleControllerProvider).solvedPuzzleIds, <String>{
      'pathmere_navigation_station',
    });

    // Reset clears the circuit; closing hides the overlay.
    await tester.tap(find.byKey(const Key('puzzle-reset-button')));
    await tester.pump();
    expect(container.read(puzzleControllerProvider).placedPieces, isEmpty);
    expect(_textOf(tester, 'puzzle-feedback'), startsWith('SELECT A PIECE'));

    await tester.tap(find.byKey(const Key('puzzle-close-button')));
    await tester.pump();
    expect(find.byKey(const Key('puzzle-overlay')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
