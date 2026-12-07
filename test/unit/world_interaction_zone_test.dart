import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldBounds box() => WorldBounds(left: -10, top: -20, right: 30, bottom: 40);

  WorldInteractionZone zone({
    String id = 'welcome_sign',
    String dialogueId = 'pathmere_welcome_sign',
    String promptLabel = 'Read sign',
    WorldBounds? bounds,
  }) => WorldInteractionZone(
    id: id,
    bounds: bounds ?? box(),
    dialogueId: dialogueId,
    promptLabel: promptLabel,
  );

  WorldInteractionZone sceneZone({
    String id = 'bakery_door',
    String targetRegionId = 'pathmere_bakery',
    WorldPoint targetEntryPoint = const WorldPoint(x: 0, y: 60),
    String promptLabel = 'Enter',
    WorldNpcFacing facing = WorldNpcFacing.up,
  }) => WorldInteractionZone.scene(
    id: id,
    bounds: box(),
    targetRegionId: targetRegionId,
    targetEntryPoint: targetEntryPoint,
    promptLabel: promptLabel,
    facing: facing,
  );

  test('stores trimmed identity fields and its bounds', () {
    final result = zone(
      id: '  welcome_sign  ',
      dialogueId: '  pathmere_welcome_sign  ',
      promptLabel: '  Read sign  ',
    );

    expect(result.id, 'welcome_sign');
    expect(result.dialogueId, 'pathmere_welcome_sign');
    expect(result.promptLabel, 'Read sign');
    expect(result.bounds, box());
  });

  test('contains points inside and on the edge, but not outside', () {
    final result = zone();

    expect(result.contains(const WorldPoint(x: 0, y: 0)), isTrue);
    expect(result.contains(const WorldPoint(x: -10, y: -20)), isTrue);
    expect(result.contains(const WorldPoint(x: 30, y: 40)), isTrue);
    expect(result.contains(const WorldPoint(x: -10.01, y: 0)), isFalse);
    expect(result.contains(const WorldPoint(x: 0, y: 40.01)), isFalse);
  });

  test('rejects blank identity fields', () {
    expect(() => zone(id: '   '), throwsArgumentError);
    expect(() => zone(dialogueId: '   '), throwsArgumentError);
    expect(() => zone(promptLabel: '   '), throwsArgumentError);
  });

  test('dialogue zones have a dialogue target and no scene target', () {
    final result = zone();

    expect(result.dialogueId, 'pathmere_welcome_sign');
    expect(result.targetRegionId, isNull);
    expect(result.targetEntryPoint, isNull);
    expect(result.isSceneTransition, isFalse);
  });

  test('scene zones carry a region, entry point and facing', () {
    final result = sceneZone(
      id: '  bakery_door  ',
      targetRegionId: '  pathmere_bakery  ',
      targetEntryPoint: const WorldPoint(x: 1, y: 2),
      promptLabel: '  Enter  ',
    );

    expect(result.id, 'bakery_door');
    expect(result.targetRegionId, 'pathmere_bakery');
    expect(result.targetEntryPoint, const WorldPoint(x: 1, y: 2));
    expect(result.promptLabel, 'Enter');
    expect(result.facing, WorldNpcFacing.up);
    expect(result.dialogueId, isNull);
    expect(result.isSceneTransition, isTrue);
    expect(result.bounds, box());
  });

  test('scene zones default their arrival facing to down', () {
    final result = WorldInteractionZone.scene(
      id: 'bakery_exit',
      bounds: box(),
      targetRegionId: 'pathmere_village_1',
      targetEntryPoint: const WorldPoint(x: -363, y: -140),
      promptLabel: 'Exit',
    );

    expect(result.facing, WorldNpcFacing.down);
  });

  test('scene zones reject blank targets and non-finite entry points', () {
    expect(() => sceneZone(id: '   '), throwsArgumentError);
    expect(() => sceneZone(promptLabel: '   '), throwsArgumentError);
    expect(() => sceneZone(targetRegionId: '   '), throwsArgumentError);
    expect(
      () => sceneZone(
        targetEntryPoint: const WorldPoint(x: double.infinity, y: 0),
      ),
      throwsArgumentError,
    );
  });
}
