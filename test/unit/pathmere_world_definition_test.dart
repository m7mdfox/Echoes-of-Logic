import 'dart:io';

import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pathmere village world definition', () {
    late final WorldDefinition definition;

    setUpAll(() {
      final file = File('assets/maps/regions/pathmere/pathmere_village_1.json');
      final source = file.readAsStringSync();
      const codec = WorldDefinitionJsonCodec();
      definition = codec.decode(source);
    });

    test('parses the authored JSON with 1600x1200 bounds and clear spawns', () {
      expect(definition.id, 'pathmere_village_1');
      expect(definition.displayName, 'Pathmere');
      expect(definition.objectiveLabel, 'Explore the village');
      expect(definition.bounds.width, closeTo(1600, 1e-9));
      expect(definition.bounds.height, closeTo(1200, 1e-9));
      expect(
        definition.backgroundImageAsset,
        'assets/maps/regions/pathmere/Village_1.png',
      );

      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y),
        isFalse,
      );
      // Turin trailing spawn sits behind the protagonist.
      final turinX = definition.spawnPoint.x;
      final turinY = definition.spawnPoint.y - 48;
      expect(inAnySolid(turinX, turinY), isFalse);
    });

    test('authored welcome-sign zone is reachable and references dialogue', () {
      final zone = definition.interactionZones.firstWhere(
        (zone) => zone.id == 'pathmere_welcome_sign',
      );

      expect(zone.id, 'pathmere_welcome_sign');
      expect(zone.dialogueId, 'pathmere_welcome_sign');
      expect(zone.promptLabel, 'Read sign');
      expect(zone.bounds.left, closeTo(505, 1e-9));
      expect(zone.bounds.top, closeTo(-106, 1e-9));
      expect(zone.bounds.right, closeTo(739, 1e-9));
      expect(zone.bounds.bottom, closeTo(-20, 1e-9));

      final overlapsSolid = definition.solidAreas.any(
        (solid) =>
            zone.bounds.left < solid.right &&
            zone.bounds.right > solid.left &&
            zone.bounds.top < solid.bottom &&
            zone.bounds.bottom > solid.top,
      );
      expect(overlapsSolid, isFalse);
    });

    test('authors Aster and Nia talk zones clear of every solid', () {
      expect(definition.interactionZones, hasLength(3));

      bool overlapsSolid(WorldInteractionZone zone) =>
          definition.solidAreas.any(
            (solid) =>
                zone.bounds.left < solid.right &&
                zone.bounds.right > solid.left &&
                zone.bounds.top < solid.bottom &&
                zone.bounds.bottom > solid.top,
          );

      final aster = definition.interactionZones.firstWhere(
        (zone) => zone.id == 'aster_talk',
      );
      expect(aster.dialogueId, 'aster_intro');
      expect(aster.promptLabel, 'Talk');
      expect(aster.bounds.left, closeTo(-182, 1e-9));
      expect(aster.bounds.top, closeTo(-15, 1e-9));
      expect(aster.bounds.right, closeTo(-118, 1e-9));
      expect(aster.bounds.bottom, closeTo(23, 1e-9));
      expect(overlapsSolid(aster), isFalse);

      final nia = definition.interactionZones.firstWhere(
        (zone) => zone.id == 'nia_talk',
      );
      expect(nia.dialogueId, 'nia_intro');
      expect(nia.promptLabel, 'Talk');
      expect(nia.bounds.left, closeTo(118, 1e-9));
      expect(nia.bounds.top, closeTo(-15, 1e-9));
      expect(nia.bounds.right, closeTo(182, 1e-9));
      expect(nia.bounds.bottom, closeTo(23, 1e-9));
      expect(overlapsSolid(nia), isFalse);
    });

    test('authors Aster and Nia placements at their feet positions', () {
      expect(definition.npcPlacements, hasLength(2));

      final aster = definition.npcPlacements.firstWhere(
        (placement) => placement.id == 'aster',
      );
      expect(aster.characterId, 'aster');
      expect(aster.position.x, closeTo(-150, 1e-9));
      expect(aster.position.y, closeTo(-52, 1e-9));
      expect(aster.facing, WorldNpcFacing.down);
      expect(aster.displayHeight, closeTo(64, 1e-9));

      final nia = definition.npcPlacements.firstWhere(
        (placement) => placement.id == 'nia',
      );
      expect(nia.characterId, 'nia');
      expect(nia.position.x, closeTo(150, 1e-9));
      expect(nia.position.y, closeTo(-41, 1e-9));
      expect(nia.facing, WorldNpcFacing.down);
      expect(nia.displayHeight, closeTo(42, 1e-9));

      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (solid) =>
            x >= solid.left &&
            x < solid.right &&
            y >= solid.top &&
            y < solid.bottom,
      );

      // Feet footprints block the player at the authored NPC positions.
      expect(inAnySolid(-150, -20), isTrue);
      expect(inAnySolid(150, -20), isTrue);

      // The placements themselves are visual centers, not collision points.
      expect(inAnySolid(aster.position.x, aster.position.y), isFalse);
      expect(inAnySolid(nia.position.x, nia.position.y), isFalse);
    });

    test('real Aster and Nia idle assets load and decode', () async {
      final animationRepository = AssetCharacterAnimationRepository(
        textSource: const RootBundleAssetTextSource(),
      );
      final imageRepository = AssetCharacterImageRepository(
        byteSource: const RootBundleAssetByteSource(),
        imageDecoder: const FlutterImageDecoder(),
      );

      const expectedDownHeights = <String, double>{'aster': 99, 'nia': 56};

      for (final characterId in <String>['aster', 'nia']) {
        final animationSet = await animationRepository
            .loadCharacterAnimationSet(characterId);

        expect(animationSet.characterId, characterId);
        expect(animationSet.bodyAnimations, hasLength(4));
        expect(animationSet.reactions, isEmpty);
        expect(animationSet.portraits, isEmpty);

        final idleFacings = animationSet.bodyAnimations
            .map((animation) => animation.facing!.value)
            .toSet();
        expect(idleFacings, {'down', 'left', 'right', 'up'});

        for (final animation in animationSet.bodyAnimations) {
          expect(animation.frameKeys, hasLength(1));
          expect(animation.loop, isTrue);
          final atlas = animationSet.atlasFor(animation.atlasPath);
          expect(atlas.frameKeys, hasLength(1));
          final frame = atlas.frame(animation.frameKeys.single);
          expect(frame, isNotNull);
          expect(frame!.height, greaterThan(0));
          if (animation.facing!.value == 'down') {
            expect(
              frame.height,
              closeTo(expectedDownHeights[characterId]!, 1e-9),
            );
          }
        }

        final imageSet = await imageRepository.loadImageSet(animationSet);
        expect(imageSet.length, 4);
        for (final entry in animationSet.atlases.entries) {
          final image = imageSet.imageFor(entry.key);
          expect(image.width, entry.value.imageWidth);
          expect(image.height, entry.value.imageHeight);
        }
        imageSet.dispose();
      }
    });

    test('contains full-structure solids (at least 18, no duplicates)', () {
      expect(definition.solidAreas.length, greaterThanOrEqualTo(18));
      expect(
        definition.solidAreas
            .map((s) => (s.left, s.top, s.width, s.height))
            .toSet()
            .length,
        definition.solidAreas.length,
      );
    });

    test('blocks sample points inside structures and borders', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      // Top and bottom perimeter borders.
      expect(inAnySolid(0, -568), isTrue);
      expect(inAnySolid(0, 544), isTrue);

      // Full building/sign bounding boxes (sample centers).
      expect(inAnySolid(-599.5, -227.5), isTrue); // left storefront
      expect(inAnySolid(-365.5, -222), isTrue); // bakery
      expect(inAnySolid(-386.5, -370.5), isTrue); // mint house
      expect(inAnySolid(12, -330), isTrue); // mint house
      expect(inAnySolid(107.5, -200), isTrue); // cafe
      expect(inAnySolid(614.5, -398.5), isTrue); // wooden house
      expect(inAnySolid(622, -157.5), isTrue); // welcome sign
      expect(inAnySolid(-28, 135), isTrue); // shop tent
      expect(inAnySolid(-574 + 90, 150 + 49), isTrue); // south mint house
    });

    test('keeps the main road corridor and spawns walkable', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      for (var x = -700; x <= 700; x += 50) {
        expect(
          inAnySolid(x.toDouble(), 0),
          isFalse,
          reason: 'road blocked at $x',
        );
      }
      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y),
        isFalse,
      );
      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y - 48),
        isFalse,
      );
    });
  });
}
