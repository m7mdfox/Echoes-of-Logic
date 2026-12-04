import 'dart:typed_data';

import 'package:echoes_of_logic/app/loaders/asset_character_animation_resources_loader.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_repository.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingAnimationRepository implements CharacterAnimationRepository {
  _FailingAnimationRepository(this.failure);

  final Object failure;

  int calls = 0;

  @override
  Future<CharacterAnimationSet> loadCharacterAnimationSet(
    String characterId,
  ) async {
    calls++;
    throw failure;
  }
}

/// Records image byte reads so a failed animation load can be shown to stop
/// before any PNG is requested.
class _RecordingByteSource implements AssetByteSource {
  int reads = 0;

  @override
  Future<Uint8List> readBytes(String assetPath) async {
    reads++;
    throw StateError('No image should be read: $assetPath');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loads the protagonist from bundled assets and hands over ownership',
    () async {
      final loader = AssetCharacterAnimationResourcesLoader();

      final resources = await loader.loadCharacter('protagonist');

      expect(resources.isDisposed, isFalse);
      expect(resources.animationSet.manifest.id, 'protagonist');
      expect(resources.bodyAnimation(BodyAnimationState.idle), isNotNull);

      resources.dispose();
      expect(resources.isDisposed, isTrue);
    },
  );

  test('loads turin from bundled assets and hands over ownership', () async {
    final loader = AssetCharacterAnimationResourcesLoader();

    final resources = await loader.loadCharacter('turin');

    expect(resources.isDisposed, isFalse);
    expect(resources.animationSet.manifest.id, 'turin');
    expect(
      resources.bodyAnimation(
        BodyAnimationState.idle,
        facing: CharacterFacing.down,
      ),
      isNotNull,
    );

    resources.dispose();
    expect(resources.isDisposed, isTrue);
  });

  test('rethrows the animation failure without reading any image', () async {
    const failure = ContentFailure(
      'Manifest could not be decoded.',
      code: 'asset_malformed',
    );
    final animationRepository = _FailingAnimationRepository(failure);
    final byteSource = _RecordingByteSource();
    final loader = AssetCharacterAnimationResourcesLoader(
      animationRepository: animationRepository,
      imageRepository: AssetCharacterImageRepository(byteSource: byteSource),
    );

    await expectLater(
      loader.loadCharacter('protagonist'),
      throwsA(same(failure)),
    );

    expect(animationRepository.calls, 1);
    expect(byteSource.reads, 0);
  });

  test('unknown character id surfaces a content failure', () async {
    final loader = AssetCharacterAnimationResourcesLoader();

    await expectLater(
      loader.loadCharacter('no-such-character'),
      throwsA(isA<ContentFailure>()),
    );
  });
}
