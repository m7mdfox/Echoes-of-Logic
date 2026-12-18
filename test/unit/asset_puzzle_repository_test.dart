import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_puzzle_repository.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_evaluation.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/placed_piece.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('reads the default puzzle asset path', () async {
    final source = _FakeAssetTextSource(text: _validPuzzleJson);
    final repository = AssetPuzzleRepository(textSource: source);

    final puzzles = await repository.loadPuzzles();

    expect(puzzles.single.id, 'p');
    expect(source.requestedPaths, <String>[
      'assets/game_data/puzzles/pathmere_navigation_station.json',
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

    expect(puzzles, hasLength(1));
    final puzzle = puzzles.single;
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
}
