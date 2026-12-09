import 'dart:ui' as ui;

import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/world/map_image_loader.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:echoes_of_logic/services/assets/enemy_art.dart';

/// Builds real character resources with the same repositories the bundled
/// loader uses. Asset reads and image decoding need the real event loop, so
/// widget tests call this through `tester.runAsync`.
Future<CharacterAnimationResources> loadCharacterResources(
  String characterId,
) async {
  final animationRepo = AssetCharacterAnimationRepository(
    textSource: const RootBundleAssetTextSource(),
  );
  final animationSet = await animationRepo.loadCharacterAnimationSet(
    characterId,
  );
  final imageRepo = AssetCharacterImageRepository(
    byteSource: const RootBundleAssetByteSource(),
    imageDecoder: const FlutterImageDecoder(),
  );
  final imageSet = await imageRepo.loadImageSet(animationSet);
  return CharacterAnimationResources(
    animationSet: animationSet,
    imageSet: imageSet,
  );
}

/// Backwards-compatible alias for the protagonist.
Future<CharacterAnimationResources> loadProtagonistResources() =>
    loadCharacterResources('protagonist');

/// Builds real Turin resources.
Future<CharacterAnimationResources> loadTurinResources() =>
    loadCharacterResources('turin');

/// Builds real Aster resources.
Future<CharacterAnimationResources> loadAsterResources() =>
    loadCharacterResources('aster');

/// Builds real Nia resources.
Future<CharacterAnimationResources> loadNiaResources() =>
    loadCharacterResources('nia');

/// Builds real Guardian resources.
Future<CharacterAnimationResources> loadGuardianResources() =>
    loadCharacterResources('guardian');

/// Hands out preloaded resources, one per [loadCharacter] call.
class StubCharacterAnimationResourcesLoader
    implements CharacterAnimationResourcesLoader {
  StubCharacterAnimationResourcesLoader(this._resources);

  final List<CharacterAnimationResources> _resources;

  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) async {
    if (calls >= _resources.length) {
      throw StateError(
        'StubCharacterAnimationResourcesLoader was called ${calls + 1} time(s) '
        'but only ${_resources.length} resource set(s) were provided.',
      );
    }
    final resources = _resources[calls];
    calls++;
    return resources;
  }
}

/// Stub [MapImageLoader] that returns a pre-decoded [ui.Image].
class StubMapImageLoader implements MapImageLoader {
  StubMapImageLoader(this.image);

  final ui.Image image;
  int calls = 0;

  @override
  Future<ui.Image> loadMapImage(String assetPath) async {
    calls++;
    return image;
  }
}

/// Loads the real Watercooler sprite through the bundled asset pipeline.
Future<EnemyArt> loadWatercoolerArt() =>
    const AssetEnemyArtLoader().loadWatercooler();

Future<EnemyArt> loadBossArt() => const AssetEnemyArtLoader().loadBoss();

/// Loads a real map image through the bundled asset pipeline.
Future<ui.Image> loadMapImageAsset(String assetPath) async {
  final byteSource = const RootBundleAssetByteSource();
  final decoder = const FlutterImageDecoder();
  final bytes = await byteSource.readBytes(assetPath);
  return decoder.decode(bytes);
}
