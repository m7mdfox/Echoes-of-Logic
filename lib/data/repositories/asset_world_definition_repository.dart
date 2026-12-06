import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Asset path of the temporary development world fixture.
const String developmentWorldAssetPath =
    'assets/maps/development/development_world.json';

/// Asset path of the Pathmere village world.
const String pathmereVillageWorldAssetPath =
    'assets/maps/regions/pathmere/pathmere_village_1.json';

/// Asset path of the second Pathmere village world, reached from the left
/// edge of the first.
const String pathmereVillage2WorldAssetPath =
    'assets/maps/regions/pathmere/pathmere_village_2.json';

/// Loads [WorldDefinition]s from bundled JSON assets.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and missing or malformed content surfaces as a
/// `ContentFailure`.
final class AssetWorldDefinitionRepository
    implements WorldDefinitionRepository {
  AssetWorldDefinitionRepository({
    required AssetTextSource textSource,
    WorldDefinitionJsonCodec codec = const WorldDefinitionJsonCodec(),
    String assetPath = pathmereVillageWorldAssetPath,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPath = assetPath;

  final AssetTextSource _textSource;
  final WorldDefinitionJsonCodec _codec;
  final String _assetPath;

  @override
  Future<WorldDefinition> loadWorldDefinition() async {
    final source = await _textSource.readText(_assetPath);
    return _codec.decode(source);
  }
}
