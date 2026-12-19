import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Loads [PuzzleDefinition]s from the bundled puzzle JSON assets.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and missing or malformed content surfaces as a
/// [ContentFailure].
final class AssetPuzzleRepository implements PuzzleRepository {
  AssetPuzzleRepository({
    required AssetTextSource textSource,
    PuzzleDefinitionJsonCodec codec = const PuzzleDefinitionJsonCodec(),
    String? assetPath,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPaths = assetPath == null
           ? [
               for (final id in navigationStationPuzzleIds)
                 'assets/game_data/puzzles/$id.json',
             ]
           : [assetPath];

  final AssetTextSource _textSource;
  final PuzzleDefinitionJsonCodec _codec;
  final List<String> _assetPaths;

  @override
  Future<List<PuzzleDefinition>> loadPuzzles() async {
    final puzzles = <PuzzleDefinition>[];
    for (final path in _assetPaths) {
      final definitions = _codec.decode(await _textSource.readText(path));
      if (definitions.isEmpty) {
        throw ContentFailure(
          'Puzzle asset "$path" contains no puzzles.',
          code: 'puzzle_content_empty',
        );
      }
      puzzles.addAll(definitions);
    }
    return puzzles;
  }
}
