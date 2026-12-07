import 'dart:ui' as ui;

import 'package:echoes_of_logic/app/loaders/asset_scene_loader.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/scene_edge_link.dart';
import 'package:echoes_of_logic/game/world/map_image_loader.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTextSource implements AssetTextSource {
  _FakeTextSource(this.texts);

  final Map<String, String> texts;
  final List<String> requestedPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    requestedPaths.add(assetPath);
    final text = texts[assetPath];
    if (text == null) {
      throw StateError('missing asset $assetPath');
    }
    return text;
  }
}

class _UnexpectedMapImageLoader implements MapImageLoader {
  @override
  Future<ui.Image> loadMapImage(String assetPath) async {
    throw StateError('no map image was expected for $assetPath');
  }
}

void main() {
  const sceneJson =
      '{"schemaVersion":1,"id":"village-x","bounds":{"width":400,"height":300},'
      '"spawn":{"x":150,"y":0},"solidAreas":[]}';
  const assetPath = 'assets/maps/regions/pathmere/village_x.json';

  AssetSceneLoader createLoader(_FakeTextSource source) => AssetSceneLoader(
    textSource: source,
    mapImageLoader: _UnexpectedMapImageLoader(),
    assetPaths: const <String, String>{'village-x': assetPath},
  );

  test('loads a registered scene from its catalog asset path', () async {
    final source = _FakeTextSource(<String, String>{assetPath: sceneJson});

    final scene = await createLoader(source).loadScene('village-x');

    expect(source.requestedPaths, <String>[assetPath]);
    expect(scene.definition.id, 'village-x');
    expect(scene.definition.spawnPoint.x, closeTo(150, 1e-9));
    expect(scene.mapImage, isNull);
  });

  test('rejects a scene that is not in the catalog', () async {
    final source = _FakeTextSource(<String, String>{});

    await expectLater(
      createLoader(source).loadScene('village-missing'),
      throwsA(
        isA<ContentFailure>().having(
          (failure) => failure.code,
          'code',
          'unknown_scene',
        ),
      ),
    );
    expect(source.requestedPaths, isEmpty);
  });

  test('rejects an asset whose world id does not match the request', () async {
    final source = _FakeTextSource(<String, String>{
      assetPath: sceneJson.replaceFirst('village-x', 'village-other'),
    });

    await expectLater(
      createLoader(source).loadScene('village-x'),
      throwsA(
        isA<ContentFailure>().having(
          (failure) => failure.code,
          'code',
          'scene_id_mismatch',
        ),
      ),
    );
  });

  test('exposes both Pathmere villages and bidirectional exits', () {
    expect(
      pathmereRegionAssetPaths.keys,
      containsAll(<String>['pathmere_village_1', 'pathmere_village_2']),
    );

    final forward = pathmereSceneLinks.singleWhere(
      (link) => link.fromWorldId == 'pathmere_village_1',
    );
    expect(forward.edge, SceneEdge.left);
    expect(forward.toWorldId, 'pathmere_village_2');
    expect(forward.entryPoint.x, greaterThan(0));

    final back = pathmereSceneLinks.singleWhere(
      (link) => link.fromWorldId == 'pathmere_village_2',
    );
    expect(back.edge, SceneEdge.right);
    expect(back.toWorldId, 'pathmere_village_1');
    expect(back.entryPoint.x, lessThan(0));
  });
}
