import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _InvalidUtf8AssetBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(<int>[0xC3, 0x28, 0xA0]));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RootBundleAssetTextSource', () {
    const source = RootBundleAssetTextSource();

    test('reads the registered development world asset', () async {
      final text = await source.readText(developmentWorldAssetPath);

      expect(text, contains('"development-world"'));
      expect(text, contains('"schemaVersion": 1'));
    });

    test('maps a missing asset to a ContentFailure', () async {
      await expectLater(
        source.readText('assets/maps/development/missing_world.json'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'asset_unavailable')
              .having(
                (failure) => failure.message,
                'message',
                contains('missing_world.json'),
              ),
        ),
      );
    });

    test('maps invalid UTF-8 asset text to a ContentFailure', () async {
      final corruptSource = RootBundleAssetTextSource(
        bundle: _InvalidUtf8AssetBundle(),
      );

      await expectLater(
        corruptSource.readText('assets/maps/development/corrupt_world.json'),
        throwsA(
          isA<ContentFailure>()
              .having((failure) => failure.code, 'code', 'asset_malformed')
              .having(
                (failure) => failure.message,
                'message',
                contains('corrupt_world.json'),
              )
              .having((failure) => failure.stackTrace, 'stackTrace', isNotNull),
        ),
      );
    });
  });
}
