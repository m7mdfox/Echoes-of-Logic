import 'dart:io';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource({this.texts = const <String, String>{}, this.failure});

  final Map<String, String> texts;
  final Object? failure;
  final List<String> requestedPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    requestedPaths.add(assetPath);
    final failure = this.failure;
    if (failure != null) {
      throw failure;
    }
    return texts[assetPath]!;
  }
}

/// Reads the bundled JSON straight from disk, like the real-asset tests do.
class _FileTextSource implements AssetTextSource {
  const _FileTextSource();

  @override
  Future<String> readText(String assetPath) async =>
      File(assetPath).readAsStringSync();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AssetWorldDefinitionRepository', () {
    test(
      'loads every region in the catalog with its authored bounds',
      () async {
        final repository = AssetWorldDefinitionRepository(
          textSource: const _FileTextSource(),
        );

        const expectedSize = <String, (double, double)>{
          'pathmere_village_1': (1600, 1200),
          'pathmere_village_2': (1600, 1200),
          'pathmere_bakery': (310, 226),
          'pathmere_cafe': (317, 237),
          'pathmere_sans_shop': (455, 236),
          'pathmere_aster_house': (316, 235),
          'pathmere_aster_room': (315, 237),
        };
        expect(pathmereRegionAssetPaths.keys, expectedSize.keys);

        for (final entry in expectedSize.entries) {
          final definition = await repository.loadWorldDefinition(entry.key);
          expect(definition.id, entry.key);
          expect(definition.bounds.width, closeTo(entry.value.$1, 1e-9));
          expect(definition.bounds.height, closeTo(entry.value.$2, 1e-9));
        }
      },
    );

    test('loads every interior by id with its display name', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: const _FileTextSource(),
      );

      const expectedNames = <String, String>{
        'pathmere_bakery': 'Pathmere Bakery',
        'pathmere_cafe': 'Pathmere Café',
        'pathmere_sans_shop': "Sans's Shop",
        'pathmere_aster_house': "Aster's House",
        'pathmere_aster_room': "Aster's Bedroom",
      };

      for (final entry in expectedNames.entries) {
        final definition = await repository.loadWorldDefinition(entry.key);
        expect(definition.displayName, entry.value);
        expect(definition.interactionZones, isNotEmpty);
        expect(
          definition.interactionZones.every((zone) => zone.isSceneTransition),
          isTrue,
        );
        expect(
          definition.backgroundImageAsset,
          startsWith('assets/maps/interiors/'),
        );
      }
    });

    test('loads Pathmere Village 2 with its authored entrance', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: const _FileTextSource(),
      );

      final definition = await repository.loadWorldDefinition(
        'pathmere_village_2',
      );

      expect(definition.displayName, 'Pathmere');
      expect(definition.objectiveLabel, 'Explore the village');
      expect(definition.spawnPoint.x, closeTo(720, 1e-9));
      expect(definition.npcPlacements, hasLength(2));
      expect(definition.interactionZones, hasLength(2));
    });

    test('loads the development fixture from an explicit asset path', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: const _FileTextSource(),
        assetPaths: const <String, String>{
          'development-world': developmentWorldAssetPath,
        },
      );

      final loaded = await repository.loadWorldDefinition('development-world');
      final expected = createDevelopmentWorldDefinition();

      expect(loaded.bounds, expected.bounds);
      expect(loaded.spawnPoint, expected.spawnPoint);
      expect(loaded.solidAreas, expected.solidAreas);
    });

    test('rejects a region that is not in the catalog', () async {
      final source = _FakeAssetTextSource();
      final repository = AssetWorldDefinitionRepository(textSource: source);

      await expectLater(
        repository.loadWorldDefinition('pathmere_missing'),
        throwsA(
          isA<ContentFailure>().having(
            (failure) => failure.code,
            'code',
            'unknown_region',
          ),
        ),
      );
      expect(source.requestedPaths, isEmpty);
    });

    test('rejects an asset whose world id does not match the region', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: _FakeAssetTextSource(
          texts: <String, String>{
            pathmereVillage2WorldAssetPath:
                '{"schemaVersion":1,"id":"pathmere_village_1",'
                '"bounds":{"width":200,"height":100},'
                '"spawn":{"x":0,"y":0},"solidAreas":[]}',
          },
        ),
      );

      await expectLater(
        repository.loadWorldDefinition('pathmere_village_2'),
        throwsA(
          isA<ContentFailure>().having(
            (failure) => failure.code,
            'code',
            'region_id_mismatch',
          ),
        ),
      );
    });

    test('propagates a ContentFailure from the text source', () async {
      const failure = ContentFailure(
        'Region asset could not be read: missing',
        code: 'asset_unavailable',
      );
      final repository = AssetWorldDefinitionRepository(
        textSource: _FakeAssetTextSource(failure: failure),
      );

      await expectLater(
        repository.loadWorldDefinition('pathmere_village_1'),
        throwsA(same(failure)),
      );
    });

    test('reports malformed content as a ContentFailure', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: _FakeAssetTextSource(
          texts: <String, String>{pathmereVillageWorldAssetPath: 'not json'},
        ),
      );

      await expectLater(
        repository.loadWorldDefinition('pathmere_village_1'),
        throwsA(
          isA<ContentFailure>().having(
            (failure) => failure.code,
            'code',
            'malformed_json',
          ),
        ),
      );
    });
  });
}
