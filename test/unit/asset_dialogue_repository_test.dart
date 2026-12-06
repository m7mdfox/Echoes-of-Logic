import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_dialogue_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssetTextSource implements AssetTextSource {
  _FakeAssetTextSource(this.assets);

  final Map<String, String> assets;
  final List<String> requestedPaths = <String>[];

  @override
  Future<String> readText(String assetPath) async {
    requestedPaths.add(assetPath);
    final source = assets[assetPath];
    if (source == null) {
      throw ContentFailure(
        'Asset "$assetPath" could not be read',
        code: 'asset_unavailable',
      );
    }
    return source;
  }
}

void main() {
  String dialogueSource({String id = 'pathmere_welcome_sign'}) =>
      jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'id': id,
        'speaker': 'Welcome Sign',
        'lines': <String>['Welcome to Pathmere.'],
      });

  test('loads a dialogue from its id-derived asset path', () async {
    final source = _FakeAssetTextSource(<String, String>{
      'assets/game_data/dialogues/pathmere_welcome_sign.json': dialogueSource(),
    });
    final repository = AssetDialogueRepository(textSource: source);

    final sequence = await repository.loadDialogue('pathmere_welcome_sign');

    expect(sequence.id, 'pathmere_welcome_sign');
    expect(sequence.speaker, 'Welcome Sign');
    expect(source.requestedPaths, <String>[
      'assets/game_data/dialogues/pathmere_welcome_sign.json',
    ]);
  });

  test('rejects a sequence whose id differs from the requested id', () async {
    final source = _FakeAssetTextSource(<String, String>{
      'assets/game_data/dialogues/requested.json': dialogueSource(
        id: 'different',
      ),
    });
    final repository = AssetDialogueRepository(textSource: source);

    await expectLater(
      repository.loadDialogue('requested'),
      throwsA(
        isA<ContentFailure>().having(
          (failure) => failure.code,
          'code',
          'dialogue_id_mismatch',
        ),
      ),
    );
  });

  test('propagates a missing-asset failure', () async {
    final repository = AssetDialogueRepository(
      textSource: _FakeAssetTextSource(<String, String>{}),
    );

    await expectLater(
      repository.loadDialogue('missing'),
      throwsA(
        isA<ContentFailure>().having(
          (failure) => failure.code,
          'code',
          'asset_unavailable',
        ),
      ),
    );
  });
}
