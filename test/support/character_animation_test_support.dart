import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Builds real protagonist resources with the same repositories the bundled
/// loader uses. Asset reads and image decoding need the real event loop, so
/// widget tests call this through `tester.runAsync`.
Future<CharacterAnimationResources> loadProtagonistResources() async {
  final animationRepo = AssetCharacterAnimationRepository(
    textSource: const RootBundleAssetTextSource(),
  );
  final animationSet = await animationRepo.loadCharacterAnimationSet(
    'protagonist',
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

/// Hands out preloaded resources, one per [loadProtagonist] call.
///
/// Resources are built ahead of the widget test with
/// [loadProtagonistResources], because asset loading cannot complete under the
/// widget tester's fake async. One instance per call matters when a screen
/// mounts more than once: each game must own resources nobody else disposes.
class StubCharacterAnimationResourcesLoader
    implements CharacterAnimationResourcesLoader {
  StubCharacterAnimationResourcesLoader(this._resources);

  final List<CharacterAnimationResources> _resources;

  /// How many times the screen asked for resources.
  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadProtagonist() async {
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
