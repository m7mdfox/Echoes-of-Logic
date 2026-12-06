import '../../core/errors/app_failure.dart';
import '../../data/repositories/asset_world_definition_repository.dart';
import '../../data/serialization/world_definition_json_codec.dart';
import '../../features/exploration/domain/scene_edge_link.dart';
import '../../features/exploration/domain/world_point.dart';
import '../../game/scene/scene_loader.dart';
import '../../game/world/map_image_loader.dart';
import '../../services/assets/asset_text_source.dart';

/// Bundled Pathmere scenes and the world definition asset for each.
const Map<String, String> pathmereSceneAssetPaths = <String, String>{
  'pathmere_village_1': pathmereVillageWorldAssetPath,
  'pathmere_village_2': pathmereVillage2WorldAssetPath,
};

/// Authored exits between the two Pathmere villages.
///
/// Each link states the boundary the player must reach and the entrance used in
/// the destination. The arrival facing is derived from the exit edge, so the
/// player keeps travelling in the same direction after the switch.
const List<SceneEdgeLink> pathmereSceneLinks = <SceneEdgeLink>[
  SceneEdgeLink(
    fromWorldId: 'pathmere_village_1',
    edge: SceneEdge.left,
    toWorldId: 'pathmere_village_2',
    entryPoint: WorldPoint(x: 720, y: 0),
  ),
  SceneEdgeLink(
    fromWorldId: 'pathmere_village_2',
    edge: SceneEdge.right,
    toWorldId: 'pathmere_village_1',
    entryPoint: WorldPoint(x: -720, y: 0),
  ),
];

/// Composition-layer implementation of [SceneLoader] for bundled Pathmere
/// content.
///
/// Asset paths, JSON decoding and map image loading stay here; the engine only
/// sees a [LoadedScene]. Used when the engine switches scenes at runtime.
final class AssetSceneLoader implements SceneLoader {
  AssetSceneLoader({
    required AssetTextSource textSource,
    required MapImageLoader mapImageLoader,
    WorldDefinitionJsonCodec codec = const WorldDefinitionJsonCodec(),
    Map<String, String> assetPaths = pathmereSceneAssetPaths,
  }) : _textSource = textSource,
       _mapImageLoader = mapImageLoader,
       _codec = codec,
       _assetPaths = Map<String, String>.unmodifiable(assetPaths);

  final AssetTextSource _textSource;
  final MapImageLoader _mapImageLoader;
  final WorldDefinitionJsonCodec _codec;
  final Map<String, String> _assetPaths;

  @override
  Future<LoadedScene> loadScene(String worldId) async {
    final assetPath = _assetPaths[worldId];
    if (assetPath == null) {
      throw ContentFailure(
        'Scene "$worldId" is not registered in the scene catalog.',
        code: 'unknown_scene',
      );
    }

    final definition = _codec.decode(await _textSource.readText(assetPath));
    if (definition.id != worldId) {
      throw ContentFailure(
        'Scene asset "$assetPath" declares world "${definition.id}", '
        'expected "$worldId".',
        code: 'scene_id_mismatch',
      );
    }

    final backgroundImageAsset = definition.backgroundImageAsset;
    final mapImage = backgroundImageAsset == null
        ? null
        : await _mapImageLoader.loadMapImage(backgroundImageAsset);
    return LoadedScene(definition: definition, mapImage: mapImage);
  }
}
