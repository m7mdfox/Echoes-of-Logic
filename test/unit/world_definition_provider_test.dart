import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeWorldDefinitionRepository implements WorldDefinitionRepository {
  _FakeWorldDefinitionRepository(this._load);

  final Future<WorldDefinition> Function(String regionId) _load;
  final List<String> requestedRegionIds = <String>[];

  int get loadCount => requestedRegionIds.length;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) {
    requestedRegionIds.add(regionId);
    return _load(regionId);
  }
}

void main() {
  final fixture = createDevelopmentWorldDefinition();

  ProviderContainer containerWith(WorldDefinitionRepository repository) {
    final container = ProviderContainer(
      overrides: [
        worldDefinitionRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('loads the requested region through the repository', () async {
    final repository = _FakeWorldDefinitionRepository((_) async => fixture);
    final container = containerWith(repository);

    final definition = await container.read(
      worldDefinitionProvider('pathmere_village_2').future,
    );

    expect(definition, same(fixture));
    expect(repository.requestedRegionIds, <String>['pathmere_village_2']);
  });

  test('propagates repository content failures unchanged', () async {
    const failure = ContentFailure(
      'World content is malformed.',
      code: 'malformed_json',
    );
    final repository = _FakeWorldDefinitionRepository(
      (_) async => throw failure,
    );
    final container = containerWith(repository);

    await expectLater(
      container.read(worldDefinitionProvider('pathmere_village_1').future),
      throwsA(same(failure)),
    );
    expect(repository.loadCount, 1);
  });

  test('initialRegionIdProvider defaults to the authored first region', () {
    final container = containerWith(
      _FakeWorldDefinitionRepository((_) async => fixture),
    );

    expect(
      container.read(initialRegionIdProvider),
      AppConstants.initialRegionId,
    );
    expect(container.read(currentRegionIdProvider), isNull);
  });
}
