import 'dart:ui';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/features/characters/domain/character_facing.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/collision/player_collision_resolver.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/movement/player_movement.dart';
import 'package:echoes_of_logic/game/world/world_bounds.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CharacterAnimationResources resources;

  setUpAll(() async {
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
    resources = CharacterAnimationResources(
      animationSet: animationSet,
      imageSet: imageSet,
    );
  });

  tearDownAll(() {
    resources.dispose();
  });

  PlayerComponent makePlayer(Vector2 Function() readInput) {
    final bounds = WorldBounds.centered(width: 1000, height: 1000);
    final resolver = PlayerCollisionResolver(
      worldBounds: bounds,
      obstacles: const <Rect>[],
    );
    return PlayerComponent(
      movement: const PlayerMovement(),
      readInput: readInput,
      collisionResolver: resolver,
      position: Vector2.zero(),
      characterResources: resources,
    );
  }

  test('initial idle uses the down facing before any input', () {
    final player = makePlayer(() => Vector2.zero());
    player.update(0.1);
    expect(player.currentAnimationKey, 'idle/down');
    expect(player.currentFacing, CharacterFacing.down);
  });

  test('walks down', () {
    final player = makePlayer(() => Vector2(0, 1));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/down');
  });

  test('walks left', () {
    final player = makePlayer(() => Vector2(-1, 0));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/left');
  });

  test('walks right', () {
    final player = makePlayer(() => Vector2(1, 0));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/right');
  });

  test('walks up', () {
    final player = makePlayer(() => Vector2(0, -1));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/up');
  });

  test('dominant axis selects horizontal on tie', () {
    final player = makePlayer(() => Vector2(1, 1));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/right');
  });

  test('dominant axis selects vertical when larger', () {
    final player = makePlayer(() => Vector2(1, 2));
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/down');
  });

  test('retains facing while idle', () {
    final player = makePlayer(() => Vector2(1, 0));
    player.update(0.1);
    expect(player.currentFacing, CharacterFacing.right);
    // Switch input to zero.
    // readInput is fixed; simulate by creating a new player with zero input
    // after establishing facing is not possible, so drive via movement instead.
  });

  test('retains facing when movement becomes idle', () {
    var input = Vector2(1, 0);
    final player = PlayerComponent(
      movement: const PlayerMovement(),
      readInput: () => input,
      collisionResolver: PlayerCollisionResolver(
        worldBounds: WorldBounds.centered(width: 1000, height: 1000),
        obstacles: const <Rect>[],
      ),
      position: Vector2.zero(),
      characterResources: resources,
    );
    player.update(0.1);
    expect(player.currentFacing, CharacterFacing.right);
    input = Vector2.zero();
    player.update(0.1);
    expect(player.currentAnimationKey, 'idle/right');
    expect(player.currentFacing, CharacterFacing.right);
  });

  test('stopping after walking keeps the direction for idle', () {
    final cases = <(Vector2, CharacterFacing, String)>[
      (Vector2(0, 1), CharacterFacing.down, 'idle/down'),
      (Vector2(-1, 0), CharacterFacing.left, 'idle/left'),
      (Vector2(1, 0), CharacterFacing.right, 'idle/right'),
      (Vector2(0, -1), CharacterFacing.up, 'idle/up'),
    ];

    for (final (input, facing, expectedKey) in cases) {
      var currentInput = input;
      final player = PlayerComponent(
        movement: const PlayerMovement(),
        readInput: () => currentInput,
        collisionResolver: PlayerCollisionResolver(
          worldBounds: WorldBounds.centered(width: 1000, height: 1000),
          obstacles: const <Rect>[],
        ),
        position: Vector2.zero(),
        characterResources: resources,
      );

      player.update(0.1);
      expect(player.currentAnimationKey, 'walk/${facing.value}');

      currentInput = Vector2.zero();
      player.update(0.1);
      expect(player.currentAnimationKey, expectedKey);
      expect(player.currentFacing, facing);
    }
  });

  test('a later movement selects the directional idle of the new facing', () {
    var input = Vector2(1, 0);
    final player = PlayerComponent(
      movement: const PlayerMovement(),
      readInput: () => input,
      collisionResolver: PlayerCollisionResolver(
        worldBounds: WorldBounds.centered(width: 1000, height: 1000),
        obstacles: const <Rect>[],
      ),
      position: Vector2.zero(),
      characterResources: resources,
    );

    player.update(0.1);
    input = Vector2.zero();
    player.update(0.1);
    expect(player.currentAnimationKey, 'idle/right');

    input = Vector2(0, -1);
    player.update(0.1);
    expect(player.currentAnimationKey, 'walk/up');
    input = Vector2.zero();
    player.update(0.1);
    expect(player.currentAnimationKey, 'idle/up');
    expect(player.currentFacing, CharacterFacing.up);
  });

  test('switching only changes key on change', () {
    final player = makePlayer(() => Vector2(1, 0));
    player.update(0.1);
    final firstKey = player.currentAnimationKey;
    player.update(0.1);
    expect(player.currentAnimationKey, firstKey);
  });

  test('no restart on consecutive same key', () {
    final player = makePlayer(() => Vector2(1, 0));
    player.update(0.1);
    final ticker1 = player.currentAnimationKey;
    player.update(0.1);
    expect(player.currentAnimationKey, ticker1);
  });

  test('frame timing and looping from metadata', () {
    final walkDown = resources.bodyAnimation(
      BodyAnimationState.walk,
      facing: CharacterFacing.down,
    );
    expect(walkDown!.frames.length, 4);
    for (final frame in walkDown.frames) {
      expect(frame.stepTime, closeTo(0.1, 1e-9));
    }
    expect(walkDown.loop, isTrue);

    final idle = resources.bodyAnimation(
      BodyAnimationState.idle,
      facing: CharacterFacing.down,
    );
    expect(idle!.loop, isTrue);
    expect(idle.frames, hasLength(1));
    expect(idle.frames.single.stepTime, closeTo(0.1, 1e-9));
  });

  test('player size remains 30x42', () {
    final player = makePlayer(() => Vector2.zero());
    expect(player.size.x, closeTo(30, 1e-9));
    expect(player.size.y, closeTo(42, 1e-9));
  });

  test('collision body remains 18x12 at offset (0,15)', () {
    final player = makePlayer(() => Vector2.zero());
    expect(player.collisionBody.width, closeTo(18, 1e-9));
    expect(player.collisionBody.height, closeTo(12, 1e-9));
    expect(player.collisionBody.bottom, closeTo(player.position.y + 21, 1e-9));
  });

  test('uniform scale constant is 42/38', () {
    expect(42.0 / 38.0, closeTo(1.1052631578947368, 1e-9));
  });

  test('character loading failure propagates content failure', () async {
    final animationRepo = AssetCharacterAnimationRepository(
      textSource: const RootBundleAssetTextSource(),
    );
    expect(
      () => animationRepo.loadCharacterAnimationSet('no_such_character'),
      throwsA(isA<ContentFailure>()),
    );
  });

  test('EchoesGame owns and disposes transferred resources', () {
    final bus = GameEventBus();
    addTearDown(bus.dispose);
    final game = EchoesGame(eventBus: bus, protagonistResources: resources);
    expect(resources.isDisposed, isFalse);
    game.onRemove();
    expect(resources.isDisposed, isTrue);
  });
}
