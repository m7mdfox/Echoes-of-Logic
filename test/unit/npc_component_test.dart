import 'dart:ui';

import 'package:echoes_of_logic/features/characters/domain/character_animation_manifest.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_requirements.dart';
import 'package:echoes_of_logic/features/characters/domain/character_animation_set.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/npc_component.dart';
import 'package:echoes_of_logic/services/assets/character_image_set.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders the requested directional idle at a stable scale', (
    tester,
  ) async {
    final resources = (await tester.runAsync(loadAsterResources))!;
    addTearDown(resources.dispose);

    final npc = NpcComponent(
      resources: resources,
      facing: WorldNpcFacing.down,
      displayHeight: 64,
      position: Vector2.zero(),
    );

    expect(npc.currentAnimationKey, 'idle/down');
    expect(npc.displayScale, closeTo(64 / 99, 1e-9));
    expect(npc.size, Vector2(64, 64));
    expect(npc.priority, 8);

    npc.update(0.016);
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    npc.render(canvas);
    recorder.endRecording().dispose();
  });

  testWidgets('maps all authored facings to their idle animations', (
    tester,
  ) async {
    final resources = (await tester.runAsync(loadNiaResources))!;
    addTearDown(resources.dispose);

    for (final facing in WorldNpcFacing.values) {
      final npc = NpcComponent(
        resources: resources,
        facing: facing,
        displayHeight: 42,
        position: Vector2.zero(),
      );
      expect(npc.currentAnimationKey, 'idle/${facing.name}');
      expect(npc.displayScale, closeTo(42 / 56, 1e-9));
    }
  });

  testWidgets('throws when the required idle animation is missing', (
    tester,
  ) async {
    final resources = CharacterAnimationResources(
      animationSet: CharacterAnimationSet(
        manifest: CharacterAnimationManifest(
          id: 'empty',
          requirements: CharacterAnimationRequirements(),
        ),
        atlases: const {},
      ),
      imageSet: CharacterImageSet(images: const {}, expectedPaths: const {}),
    );
    addTearDown(resources.dispose);

    expect(
      () => NpcComponent(
        resources: resources,
        facing: WorldNpcFacing.down,
        displayHeight: 32,
        position: Vector2.zero(),
      ),
      throwsStateError,
    );
  });
}
