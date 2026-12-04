import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource({this.text, this.failure});

  final String? text;
  final Object? failure;
  String? requestedPath;
  int readCount = 0;

  @override
  Future<String> readText(String assetPath) async {
    readCount++;
    requestedPath = assetPath;
    final failure = this.failure;
    if (failure != null) {
      throw failure;
    }
    return text!;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AssetWorldDefinitionRepository', () {
    test(
      'loads the development fixture identical to the domain fixture',
      () async {
        final repository = AssetWorldDefinitionRepository(
          textSource: const RootBundleAssetTextSource(),
          assetPath: developmentWorldAssetPath,
        );

        final loaded = await repository.loadWorldDefinition();
        final expected = createDevelopmentWorldDefinition();

        expect(loaded.id, expected.id);
        expect(loaded.bounds, expected.bounds);
        expect(loaded.spawnPoint, expected.spawnPoint);
        expect(loaded.solidAreas, expected.solidAreas);
      },
    );

    test('reads the default pathmere asset path', () async {
      final source = _FakeAssetTextSource(text: '{}');
      final repository = AssetWorldDefinitionRepository(textSource: source);

      await expectLater(
        repository.loadWorldDefinition(),
        throwsA(isA<ContentFailure>()),
      );
      expect(source.requestedPath, pathmereVillageWorldAssetPath);
      expect(source.readCount, 1);
    });

    test('uses an explicit asset path', () async {
      final source = _FakeAssetTextSource(
        text:
            '{"schemaVersion":1,"id":"custom","bounds":{"width":200,'
            '"height":100},"spawn":{"x":10,"y":-5},"solidAreas":[]}',
      );
      final repository = AssetWorldDefinitionRepository(
        textSource: source,
        assetPath: 'assets/maps/custom.json',
      );

      final definition = await repository.loadWorldDefinition();

      expect(source.requestedPath, 'assets/maps/custom.json');
      expect(definition.id, 'custom');
      expect(definition.bounds.width, closeTo(200, 1e-9));
      expect(definition.spawnPoint.x, closeTo(10, 1e-9));
    });

    test('propagates a ContentFailure from the text source', () async {
      const failure = ContentFailure(
        'Asset "assets/maps/development/development_world.json" could not be '
        'read: missing',
        code: 'asset_unavailable',
      );
      final repository = AssetWorldDefinitionRepository(
        textSource: _FakeAssetTextSource(failure: failure),
      );

      await expectLater(
        repository.loadWorldDefinition(),
        throwsA(same(failure)),
      );
    });

    test('reports malformed content as a ContentFailure', () async {
      final repository = AssetWorldDefinitionRepository(
        textSource: _FakeAssetTextSource(text: 'not json'),
      );

      await expectLater(
        repository.loadWorldDefinition(),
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
