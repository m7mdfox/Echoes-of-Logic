import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_quest_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource({this.text, this.failure});

  final String? text;
  final Object? failure;
  final List<String> requestedPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    requestedPaths.add(assetPath);
    if (failure != null) {
      throw failure!;
    }
    return text!;
  }
}

void main() {
  test('reads the default quest asset path', () async {
    final source = _FakeAssetTextSource(
      text:
          '{"schemaVersion":1,"quests":[{"id":"q","displayName":"Q",'
          '"steps":[{"id":"s","objective":"go"}]}]}',
    );
    final repository = AssetQuestRepository(textSource: source);

    final quests = await repository.loadQuests();

    expect(quests.single.id, 'q');
    expect(source.requestedPaths, <String>[
      'assets/game_data/quests/pathmere_chapter_1.json',
    ]);
  });

  test('uses an explicit asset path', () async {
    final source = _FakeAssetTextSource(
      text:
          '{"schemaVersion":1,"quests":[{"id":"custom","displayName":"C",'
          '"steps":[{"id":"s","objective":"go"}]}]}',
    );
    final repository = AssetQuestRepository(
      textSource: source,
      assetPath: 'assets/game_data/quests/custom.json',
    );

    final quests = await repository.loadQuests();

    expect(source.requestedPaths, <String>[
      'assets/game_data/quests/custom.json',
    ]);
    expect(quests.single.id, 'custom');
  });

  test('propagates a missing-asset failure', () async {
    final repository = AssetQuestRepository(
      textSource: _FakeAssetTextSource(
        failure: const ContentFailure('missing', code: 'asset_unavailable'),
      ),
    );

    await expectLater(
      repository.loadQuests(),
      throwsA(
        isA<ContentFailure>().having(
          (f) => f.code,
          'code',
          'asset_unavailable',
        ),
      ),
    );
  });
}
