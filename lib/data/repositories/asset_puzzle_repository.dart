import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Bundled puzzle content for the initial region.
const String puzzleAssetPath =
    'assets/game_data/puzzles/pathmere_navigation_station.json';

/// Loads [PuzzleDefinition]s from a bundled puzzle JSON asset.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and missing or malformed content surfaces as a
/// [ContentFailure].
final class AssetPuzzleRepository implements PuzzleRepository {
  AssetPuzzleRepository({
    required AssetTextSource textSource,
    PuzzleDefinitionJsonCodec codec = const PuzzleDefinitionJsonCodec(),
    String assetPath = puzzleAssetPath,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPath = assetPath;

  final AssetTextSource _textSource;
  final PuzzleDefinitionJsonCodec _codec;
  final String _assetPath;

  @override
  Future<List<PuzzleDefinition>> loadPuzzles() async {
    final source = await _textSource.readText(_assetPath);
    final puzzles = _codec.decode(source);
    if (puzzles.isEmpty) {
      throw const ContentFailure(
        'Puzzle asset contains no puzzles.',
        code: 'puzzle_content_empty',
      );
    }
    return puzzles;
  }
}
