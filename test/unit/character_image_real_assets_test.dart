import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('real character image assets', () {
    test('loads protagonist images with correct dimensions', () async {
      final animationRepo = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final animationSet = await animationRepo.loadCharacterAnimationSet(
        'protagonist',
      );

      final imageRepo = AssetCharacterImageRepository(
        byteSource: RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );
      final imageSet = await imageRepo.loadImageSet(animationSet);

      expect(imageSet.length, 10);

      // Verify dimensions match atlas metadata.
      for (final entry in animationSet.atlases.entries) {
        final image = imageSet.imageFor(entry.key);
        expect(image.width, entry.value.imageWidth);
        expect(image.height, entry.value.imageHeight);
      }

      imageSet.dispose();
    });

    test('loads turin images with correct dimensions', () async {
      final animationRepo = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final animationSet = await animationRepo.loadCharacterAnimationSet(
        'turin',
      );

      final imageRepo = AssetCharacterImageRepository(
        byteSource: RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );
      final imageSet = await imageRepo.loadImageSet(animationSet);

      expect(imageSet.length, 16);

      for (final entry in animationSet.atlases.entries) {
        final image = imageSet.imageFor(entry.key);
        expect(image.width, entry.value.imageWidth);
        expect(image.height, entry.value.imageHeight);
      }

      imageSet.dispose();
    });
  });
}
