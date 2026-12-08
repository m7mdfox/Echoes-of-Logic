import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('real character animation assets', () {
    test('loads protagonist manifest and atlases', () async {
      final repository = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );

      final set = await repository.loadCharacterAnimationSet('protagonist');

      expect(set.characterId, 'protagonist');
      expect(set.bodyAnimations, hasLength(11));
      expect(set.reactions, isEmpty);
      expect(set.portraits, isEmpty);

      // Verify specific body animations.
      final states = set.bodyAnimations.map((a) => a.state.value).toList();
      expect(states, contains('idle'));
      expect(states, contains('walk'));
      expect(states, contains('attack'));

      // Verify walk has 4 facings.
      final walkFacings = set.bodyAnimations
          .where((a) => a.state.value == 'walk')
          .map((a) => a.facing!.value)
          .toSet();
      expect(walkFacings, {'down', 'left', 'right', 'up'});

      // Verify idle covers all four facings with the static one-frame artwork.
      final idleAnimations = set.bodyAnimations
          .where((a) => a.state.value == 'idle' && a.facing != null)
          .toList();
      expect(idleAnimations.map((a) => a.facing!.value).toSet(), {
        'down',
        'left',
        'right',
        'up',
      });
      for (final animation in idleAnimations) {
        expect(animation.frameKeys, hasLength(1));
        expect(animation.loop, isTrue);
        final atlas = set.atlasFor(animation.atlasPath);
        expect(atlas.frameKeys, hasLength(1));
        expect(atlas.imageWidth, 19);
        expect(atlas.imageHeight, 38);
        final frame = atlas.frame(animation.frameKeys.single);
        expect(frame, isNotNull);
        expect(frame!.width, 19);
        expect(frame.height, 38);
        expect(frame.durationMs, 100);
      }

      // The non-directional idle entry is intentionally preserved.
      expect(
        set.bodyAnimations.any(
          (a) => a.state.value == 'idle' && a.facing == null,
        ),
        isTrue,
      );

      // The battle idle is its own state: six authored frames, no facing, and
      // it must never be the same entry the overworld's one-frame idle uses.
      final battleIdle = set.bodyAnimations.singleWhere(
        (a) => a.state.value == 'idle_battle',
      );
      expect(battleIdle.facing, isNull);
      expect(battleIdle.frameKeys, hasLength(6));
      expect(battleIdle.loop, isTrue);
      final battleAtlas = set.atlasFor(battleIdle.atlasPath);
      expect(battleAtlas.imageWidth, 216);
      expect(battleAtlas.imageHeight, 38);
      expect(battleAtlas.frameKeys, hasLength(6));
      for (final key in battleIdle.frameKeys) {
        final frame = battleAtlas.frame(key);
        expect(frame, isNotNull);
        expect(frame!.width, 36);
        expect(frame.height, 38);
      }

      // Verify atlas count matches unique references.
      expect(set.atlases, hasLength(10));

      // Verify each atlas loads and has frames.
      for (final atlas in set.atlases.values) {
        expect(atlas.frameKeys, isNotEmpty);
      }
    });

    test('protagonist manifest requires all four idle facings', () async {
      final repository = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final set = await repository.loadCharacterAnimationSet('protagonist');

      final idleRequirement = set.manifest.requirements.bodyRequirements
          .firstWhere((requirement) => requirement.state.value == 'idle');
      expect(idleRequirement.facings.map((facing) => facing.value).toSet(), {
        'down',
        'left',
        'right',
        'up',
      });
    });

    test('loads turin manifest and atlases', () async {
      final repository = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );

      final set = await repository.loadCharacterAnimationSet('turin');

      expect(set.characterId, 'turin');
      expect(set.bodyAnimations, hasLength(8));
      expect(set.reactions, hasLength(2));
      expect(set.portraits, hasLength(6));

      // Verify idle has 4 facings.
      final idleFacings = set.bodyAnimations
          .where((a) => a.state.value == 'idle')
          .map((a) => a.facing!.value)
          .toSet();
      expect(idleFacings, {'down', 'left', 'right', 'up'});

      // Verify walk has 4 facings.
      final walkFacings = set.bodyAnimations
          .where((a) => a.state.value == 'walk')
          .map((a) => a.facing!.value)
          .toSet();
      expect(walkFacings, {'down', 'left', 'right', 'up'});

      // Verify reactions.
      final reactionIds = set.reactions.map((r) => r.id).toSet();
      expect(reactionIds, {'charge', 'surprised'});

      // Verify portraits.
      final portraitIds = set.portraits.map((p) => p.id).toSet();
      expect(portraitIds, {
        'angry',
        'for_real',
        'happy',
        'normal',
        'sad',
        'worried',
      });

      // Verify atlas count: 4 idle + 4 walk + 2 reactions + 6 portraits = 16 unique.
      expect(set.atlases, hasLength(16));
    });

    test('protagonist has no unreferenced atlases', () async {
      final repository = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final set = await repository.loadCharacterAnimationSet('protagonist');

      // Each body animation references a unique atlas.
      final referencedPaths = set.bodyAnimations
          .map((a) => a.atlasPath)
          .toSet();
      expect(set.atlases.keys.toSet(), referencedPaths);
    });

    test('turin has no unreferenced atlases', () async {
      final repository = AssetCharacterAnimationRepository(
        textSource: RootBundleAssetTextSource(),
      );
      final set = await repository.loadCharacterAnimationSet('turin');

      final referencedPaths = <String>{};
      for (final a in set.bodyAnimations) {
        referencedPaths.add(a.atlasPath);
      }
      for (final r in set.reactions) {
        referencedPaths.add(r.atlasPath);
      }
      for (final p in set.portraits) {
        referencedPaths.add(p.atlasPath);
      }
      expect(set.atlases.keys.toSet(), referencedPaths);
    });
  });
}
