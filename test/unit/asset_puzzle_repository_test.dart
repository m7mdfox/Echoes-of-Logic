import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_puzzle_repository.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_evaluation.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/navigation_station_solutions.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource({this.text, this.failure});

  final String? text;
  final Object? failure;
  final List<String> requestedPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    requestedPaths.add(assetPath);
    if (failure != null) {
      throw failure!;
    }
    return text!;
  }
}

const String _validPuzzleJson =
    '{"schemaVersion":2,"puzzles":[{"id":"p","title":"P","description":"D",'
    '"grid":{"rows":1,"cols":3},'
    '"inventory":[{"type":"straight","quantity":1}],'
    '"cells":['
    '{"row":0,"col":0,"type":"source","sides":["east"],"baseSignal":2},'
    '{"row":0,"col":2,"type":"target","sides":["west"],"targetSignal":2}'
    ']}]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reads the default station asset paths in sequence', () async {
    final source = _FakeAssetTextSource(text: _validPuzzleJson);
    final repository = AssetPuzzleRepository(textSource: source);

    final puzzles = await repository.loadPuzzles();

    expect(puzzles, hasLength(3));
    expect(source.requestedPaths, <String>[
      'assets/game_data/puzzles/pathmere_navigation_station.json',
      'assets/game_data/puzzles/pathmere_navigation_relay_2.json',
      'assets/game_data/puzzles/pathmere_navigation_core_3.json',
    ]);
  });

  test('uses an explicit asset path', () async {
    final source = _FakeAssetTextSource(text: _validPuzzleJson);
    final repository = AssetPuzzleRepository(
      textSource: source,
      assetPath: 'assets/game_data/puzzles/custom.json',
    );

    await repository.loadPuzzles();

    expect(source.requestedPaths, <String>[
      'assets/game_data/puzzles/custom.json',
    ]);
  });

  test('propagates a missing-asset failure', () async {
    final repository = AssetPuzzleRepository(
      textSource: _FakeAssetTextSource(
        failure: const ContentFailure('missing', code: 'asset_unavailable'),
      ),
    );

    await expectLater(
      repository.loadPuzzles(),
      throwsA(
        isA<ContentFailure>().having(
          (failure) => failure.code,
          'code',
          'asset_unavailable',
        ),
      ),
    );
  });

  test('loads the real Pathmere navigation station asset', () async {
    final repository = AssetPuzzleRepository(
      textSource: const RootBundleAssetTextSource(),
    );

    final puzzles = await repository.loadPuzzles();

    expect(puzzles.map((puzzle) => puzzle.id), navigationStationPuzzleIds);
    final puzzle = puzzles.first;
    expect(puzzle.id, 'pathmere_navigation_station');
    expect(puzzle.rows, 4);
    expect(puzzle.cols, 7);
    expect(puzzle.inventory[CircuitPieceType.straight], 2);
    expect(puzzle.inventory[CircuitPieceType.corner], 7);
    expect(
      puzzle.evaluate(const <CircuitCoordinate, PlacedPiece>{}).isConnected,
      isFalse,
    );
  });

  for (
    var stageIndex = 1;
    stageIndex < navigationStationPuzzleIds.length;
    stageIndex++
  ) {
    final id = navigationStationPuzzleIds[stageIndex];
    test('$id has a solution within its authored inventory', () async {
      final repository = AssetPuzzleRepository(
        textSource: const RootBundleAssetTextSource(),
      );
      final puzzle = (await repository.loadPuzzles()).singleWhere(
        (puzzle) => puzzle.id == id,
      );
      final solution = <CircuitCoordinate, PlacedPiece>{
        for (final (type, row, col, rotation)
            in navigationStationSolutions[stageIndex])
          (row, col): PlacedPiece(type: type, rotationQuarterTurns: rotation),
      };
      for (final type in CircuitPieceType.values) {
        expect(
          solution.values.where((piece) => piece.type == type).length,
          lessThanOrEqualTo(puzzle.inventory[type] ?? 0),
          reason: type.name,
        );
      }
      expect(
        solution.keys.every(
          (cell) => puzzle.cellAt(cell.$1, cell.$2)?.isEmpty ?? true,
        ),
        isTrue,
      );
      final result = puzzle.evaluate(solution);
      expect(result.isSolved, isTrue);
      expect(result.actualSignal, puzzle.targetSignal);
    });
  }
}
