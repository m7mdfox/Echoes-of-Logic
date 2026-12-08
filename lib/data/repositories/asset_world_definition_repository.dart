import 'package:echoes_of_logic/core/errors/app_failure.dart';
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

/// Asset paths of the three Pathmere shop interiors.
const String pathmereBakeryWorldAssetPath =
    'assets/maps/interiors/bakery_world.json';
const String pathmereCafeWorldAssetPath =
    'assets/maps/interiors/cafe_world.json';
const String pathmereSansShopWorldAssetPath =
    'assets/maps/interiors/sans_world.json';

/// Asset paths of Aster's house and its sticker-door bedroom.
const String pathmereAsterHouseWorldAssetPath =
    'assets/maps/interiors/aster_house_world.json';
const String pathmereAsterRoomWorldAssetPath =
    'assets/maps/interiors/aster_room_world.json';

/// Every playable region and the world definition asset that authors it.
///
/// This is the single region catalog: the repository resolves `Continue` and
/// in-game transitions through it, and `AssetSceneLoader` reuses it instead of
/// keeping a second copy of the paths.
const Map<String, String> pathmereRegionAssetPaths = <String, String>{
  'pathmere_village_1': pathmereVillageWorldAssetPath,
  'pathmere_village_2': pathmereVillage2WorldAssetPath,
  'pathmere_bakery': pathmereBakeryWorldAssetPath,
  'pathmere_cafe': pathmereCafeWorldAssetPath,
  'pathmere_sans_shop': pathmereSansShopWorldAssetPath,
  'pathmere_aster_house': pathmereAsterHouseWorldAssetPath,
  'pathmere_aster_room': pathmereAsterRoomWorldAssetPath,
};

/// NPC characters that can appear in a Pathmere region.
///
/// The game screen preloads these on top of the starting region's own
/// placements, so a scene switch into a region that places them always finds
/// their animation resources. It is the union of `npcs[].characterId` across
/// [pathmereRegionAssetPaths].
const List<String> pathmereNpcCharacterIds = <String>[
  'aster',
  'nia',
  'guardian',
];

/// Loads [WorldDefinition]s from bundled JSON assets.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and unknown regions, missing or malformed content surface
/// as a `ContentFailure`.
final class AssetWorldDefinitionRepository
    implements WorldDefinitionRepository {
  AssetWorldDefinitionRepository({
    required AssetTextSource textSource,
    WorldDefinitionJsonCodec codec = const WorldDefinitionJsonCodec(),
    Map<String, String> assetPaths = pathmereRegionAssetPaths,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPaths = Map<String, String>.unmodifiable(assetPaths);

  final AssetTextSource _textSource;
  final WorldDefinitionJsonCodec _codec;
  final Map<String, String> _assetPaths;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async {
    final assetPath = _assetPaths[regionId];
    if (assetPath == null) {
      throw ContentFailure(
        'Region "$regionId" is not registered in the region catalog.',
        code: 'unknown_region',
      );
    }

    final definition = _codec.decode(await _textSource.readText(assetPath));
    if (definition.id != regionId) {
      throw ContentFailure(
        'Region asset "$assetPath" declares world "${definition.id}", '
        'expected "$regionId".',
        code: 'region_id_mismatch',
      );
    }
    return definition;
  }
}
