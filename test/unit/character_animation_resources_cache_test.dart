import 'dart:async';

import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/characters/domain/body_animation_state.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_cache.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts loads and hands out the results the test provides.
final class _CountingLoader implements CharacterAnimationResourcesLoader {
  _CountingLoader(this._results);

  final List<Future<CharacterAnimationResources> Function()> _results;
  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) {
    final index = calls;
    calls++;
    if (index >= _results.length) {
      throw StateError('unexpected load $calls');
    }
    return _results[index]();
  }
}

Future<CharacterAnimationResources> _realProtagonist() async {
  final animationSet = await AssetCharacterAnimationRepository(
    textSource: const RootBundleAssetTextSource(),
  ).loadCharacterAnimationSet('protagonist');
  final imageSet = await AssetCharacterImageRepository(
    byteSource: const RootBundleAssetByteSource(),
    imageDecoder: const FlutterImageDecoder(),
  ).loadImageSet(animationSet);
  return CharacterAnimationResources(
    animationSet: animationSet,
    imageSet: imageSet,
  );
}

final BodyAnimationState _battleIdleState = BodyAnimationState('idle_battle');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('decodes a character once and reuses it for later loads', () async {
    final resources = await _realProtagonist();
    final loader = _CountingLoader([() async => resources]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    final first = await cache.load('protagonist');
    final second = await cache.load('protagonist');

    expect(loader.calls, 1, reason: 'one decode per character per session');
    expect(
      identical(first, second),
      isFalse,
      reason: 'each caller owns its own view of the decoded images',
    );

    // Both views are borrowed, so the battle can dispose its own without
    // freeing images the overworld is still drawing.
    first.dispose();
    expect(resources.isDisposed, isFalse);
    expect(second.bodyAnimation(_battleIdleState), isNotNull);
  });

  test('peek hands the art over synchronously once it is decoded', () async {
    final resources = await _realProtagonist();
    final loader = _CountingLoader([() async => resources]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    expect(cache.peek('protagonist'), isNull);
    await cache.load('protagonist');

    final ready = cache.peek('protagonist');
    expect(ready, isNotNull);
    expect(ready!.bodyAnimation(_battleIdleState), isNotNull);
    ready.dispose();
    expect(resources.isDisposed, isFalse);
  });

  test('concurrent loads share the in-flight decode', () async {
    final completer = Completer<CharacterAnimationResources>();
    final loader = _CountingLoader([() => completer.future]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    final pending = Future.wait([
      cache.load('protagonist'),
      cache.load('protagonist'),
    ]);
    final resources = await _realProtagonist();
    completer.complete(resources);
    final loaded = await pending;

    expect(loader.calls, 1);
    loaded[0].dispose();
    loaded[1].dispose();
    expect(resources.isDisposed, isFalse);
  });

  test('a failed decode is evicted so a later load can retry', () async {
    final resources = await _realProtagonist();
    final loader = _CountingLoader([
      () => Future<CharacterAnimationResources>.error(
        StateError('decode failed'),
      ),
      () async => resources,
    ]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    await expectLater(cache.load('protagonist'), throwsStateError);
    final retried = await cache.load('protagonist');

    expect(loader.calls, 2);
    expect(retried.animationSet.characterId, 'protagonist');
  });

  test('preload starts the decode without surfacing a failure', () async {
    final loader = _CountingLoader([
      () => Future<CharacterAnimationResources>.error(StateError('boom')),
    ]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    cache.preload('protagonist');
    await Future<void>.delayed(Duration.zero);

    expect(loader.calls, 1);
  });

  test('dispose releases the owned images exactly once', () async {
    final resources = await _realProtagonist();
    final loader = _CountingLoader([() async => resources]);
    final cache = CharacterAnimationResourcesCache(loader: loader);

    final borrowed = await cache.load('protagonist');
    cache.dispose();
    cache.dispose();

    expect(cache.isDisposed, isTrue);
    expect(resources.isDisposed, isTrue);
    expect(borrowed.isDisposed, isFalse);
    await expectLater(cache.load('protagonist'), throwsA(isA<StateError>()));
  });

  test('the cached protagonist exposes the battle idle strip', () async {
    final resources = await _realProtagonist();
    final loader = _CountingLoader([() async => resources]);
    final cache = CharacterAnimationResourcesCache(loader: loader);
    addTearDown(cache.dispose);

    final battle = await cache.load('protagonist');
    final idle = battle.bodyAnimation(_battleIdleState);

    expect(battle.animationSet.bodyAnimations, hasLength(11));
    expect(idle, isNotNull);
    expect(idle!.frames, hasLength(6));
  });
}
