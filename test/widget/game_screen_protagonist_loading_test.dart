import 'dart:async';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_animation_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_character_image_repository.dart';
import 'package:echoes_of_logic/data/services/asset_byte_source.dart';
import 'package:echoes_of_logic/data/services/image_decoder.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition() async => definition;
}

/// Loader whose result the test controls, so loading can be resolved or failed
/// at a precise point in the widget lifecycle.
class _CompleterLoader implements CharacterAnimationResourcesLoader {
  _CompleterLoader(this._completer);

  final Completer<CharacterAnimationResources> _completer;

  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadProtagonist() {
    calls++;
    return _completer.future;
  }
}

/// Builds real protagonist resources with the same repositories the bundled
/// loader uses. Asset reads and image decoding need the real event loop, so
/// widget tests call this through `tester.runAsync`.
Future<CharacterAnimationResources> _loadProtagonistResources() async {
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

Widget _appWith(
  WorldDefinition definition,
  CharacterAnimationResourcesLoader loader,
) {
  return ProviderScope(
    overrides: [
      worldDefinitionRepositoryProvider.overrideWithValue(
        _StubWorldDefinitionRepository(definition),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(loader),
    ],
    child: const MaterialApp(home: GameScreen()),
  );
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('disposes resources that complete after the screen is disposed', (
    tester,
  ) async {
    final completer = Completer<CharacterAnimationResources>();
    final loader = _CompleterLoader(completer);

    await tester.pumpWidget(
      _appWith(createDevelopmentWorldDefinition(), loader),
    );
    await tester.pump();

    expect(loader.calls, 1);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);

    final resources = (await tester.runAsync(_loadProtagonistResources))!;
    expect(resources.isDisposed, isFalse);

    await _unmount(tester);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);

    // The load resolves only after the view is gone: no game may be built, and
    // the screen must release the resources it just received.
    completer.complete(resources);
    await tester.pump();
    await tester.pump();

    expect(resources.isDisposed, isTrue);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
  });

  testWidgets('shows the world error view when protagonist loading fails', (
    tester,
  ) async {
    final completer = Completer<CharacterAnimationResources>();
    final loader = _CompleterLoader(completer);

    await tester.pumpWidget(
      _appWith(createDevelopmentWorldDefinition(), loader),
    );
    await tester.pump();

    expect(loader.calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);

    completer.completeError(
      const ContentFailure(
        'Protagonist images could not be decoded.',
        code: 'image_decode_failed',
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('WORLD CONTENT FAILED TO LOAD'), findsOneWidget);
    expect(
      find.text('Protagonist images could not be decoded.'),
      findsOneWidget,
    );
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposes the transferred resources on normal teardown', (
    tester,
  ) async {
    final completer = Completer<CharacterAnimationResources>();
    final loader = _CompleterLoader(completer);

    await tester.pumpWidget(
      _appWith(createDevelopmentWorldDefinition(), loader),
    );
    await tester.pump();

    final resources = (await tester.runAsync(_loadProtagonistResources))!;
    completer.complete(resources);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byType(GameWidget<EchoesGame>), findsOneWidget);
    expect(resources.isDisposed, isFalse);

    await _unmount(tester);

    expect(find.byType(GameWidget<EchoesGame>), findsNothing);
    expect(resources.isDisposed, isTrue);
  });

  test('a game discarded before mounting releases through its own API', () async {
    final resources = await _loadProtagonistResources();
    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);

    final game = EchoesGame(
      eventBus: eventBus,
      protagonistResources: resources,
    );
    expect(resources.isDisposed, isFalse);

    // Mirrors `_WorldGameViewState.dispose` for a game whose `GameWidget` never
    // attached. Repeated release is a no-op, so a later widget teardown is
    // harmless.
    game.disposeProtagonistResources();
    expect(resources.isDisposed, isTrue);
    game.disposeProtagonistResources();
    expect(resources.isDisposed, isTrue);
  });
}
