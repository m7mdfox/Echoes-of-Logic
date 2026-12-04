import '../../data/repositories/asset_character_animation_repository.dart';
import '../../data/repositories/asset_character_image_repository.dart';
import '../../data/services/asset_byte_source.dart';
import '../../data/services/image_decoder.dart';
import '../../features/characters/domain/character_animation_repository.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/characters/character_animation_resources_loader.dart';
import '../../services/assets/asset_text_source.dart';

/// Composition-layer implementation of [CharacterAnimationResourcesLoader].
///
/// Wires the asset-backed animation metadata repository to the asset-backed
/// image repository and builds the runtime aggregate. This lives in `lib/app`
/// because it composes `lib/data` adapters with `lib/game` types, which neither
/// of those layers may do on its own.
final class AssetCharacterAnimationResourcesLoader
    implements CharacterAnimationResourcesLoader {
  AssetCharacterAnimationResourcesLoader({
    CharacterAnimationRepository? animationRepository,
    AssetCharacterImageRepository? imageRepository,
  }) : _animationRepository =
           animationRepository ??
           AssetCharacterAnimationRepository(
             textSource: const RootBundleAssetTextSource(),
           ),
       _imageRepository =
           imageRepository ??
           AssetCharacterImageRepository(
             byteSource: const RootBundleAssetByteSource(),
             imageDecoder: const FlutterImageDecoder(),
           );

  /// Retained for documentation; the loader no longer fronts a single character.
  static const String protagonistCharacterId = 'protagonist';

  final CharacterAnimationRepository _animationRepository;
  final AssetCharacterImageRepository _imageRepository;

  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) async {
    final animationSet = await _animationRepository.loadCharacterAnimationSet(
      characterId,
    );
    final imageSet = await _imageRepository.loadImageSet(animationSet);
    try {
      return CharacterAnimationResources(
        animationSet: animationSet,
        imageSet: imageSet,
      );
    } catch (_) {
      // Defensive only: this constructor currently cannot throw, so the branch
      // is unreachable today. It exists so that, if the aggregate ever starts
      // rejecting its inputs before taking ownership, the images decoded above
      // are not orphaned - nothing else owns them yet.
      imageSet.dispose();
      rethrow;
    }
  }
}
