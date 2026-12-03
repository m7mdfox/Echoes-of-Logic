import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeWorldDefinitionRepository implements WorldDefinitionRepository {
  _FakeWorldDefinitionRepository(this._load);

  final Future<WorldDefinition> Function() _load;
  int loadCount = 0;

  @override
  Future<WorldDefinition> loadWorldDefinition() {
    loadCount++;
    return _load();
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

  test('loads the world definition through the repository', () async {
    final repository = _FakeWorldDefinitionRepository(() async => fixture);
    final container = containerWith(repository);

    final definition = await container.read(worldDefinitionProvider.future);

    expect(definition, same(fixture));
    expect(repository.loadCount, 1);
  });

  test('propagates repository content failures unchanged', () async {
    const failure = ContentFailure(
      'World content is malformed.',
      code: 'malformed_json',
    );
    final repository = _FakeWorldDefinitionRepository(
      () async => throw failure,
    );
    final container = containerWith(repository);

    await expectLater(
      container.read(worldDefinitionProvider.future),
      throwsA(same(failure)),
    );
    expect(repository.loadCount, 1);
  });
}
