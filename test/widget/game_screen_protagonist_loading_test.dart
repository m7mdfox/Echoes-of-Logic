import 'dart:async';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/features/exploration/domain/development_world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

/// Loader whose result the test controls, so loading can be resolved or failed
/// at a precise point in the widget lifecycle.
class _CompleterLoader implements CharacterAnimationResourcesLoader {
  _CompleterLoader(this._completers);

  final List<Completer<CharacterAnimationResources>> _completers;

  int calls = 0;

  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) {
    calls++;
    final index = calls - 1;
    if (index < _completers.length) {
      return _completers[index].future;
    }
    throw StateError('No completer provided for call $calls');
  }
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
    final loader = _CompleterLoader([completer]);

    await tester.pumpWidget(
      _appWith(createDevelopmentWorldDefinition(), loader),
    );
    await tester.pump();

    expect(loader.calls, 1);
    expect(find.byType(GameWidget<EchoesGame>), findsNothing);

    final resources = (await tester.runAsync(loadProtagonistResources))!;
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
    final loader = _CompleterLoader([completer]);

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
    final turinResources = (await tester.runAsync(loadTurinResources))!;
    final turinCompleter = Completer<CharacterAnimationResources>()
      ..complete(turinResources);
    final protagonistCompleter = Completer<CharacterAnimationResources>();
    final loader = _CompleterLoader([protagonistCompleter, turinCompleter]);

    await tester.pumpWidget(
      _appWith(createDevelopmentWorldDefinition(), loader),
    );
    await tester.pump();

    final resources = (await tester.runAsync(loadProtagonistResources))!;
    protagonistCompleter.complete(resources);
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

  test(
    'a game discarded before mounting releases through its own API',
    () async {
      final resources = await loadProtagonistResources();
      final eventBus = GameEventBus();
      addTearDown(eventBus.dispose);

      final game = EchoesGame(
        eventBus: eventBus,
        protagonistResources: resources,
      );
      expect(resources.isDisposed, isFalse);

      game.disposeProtagonistResources();
      expect(resources.isDisposed, isTrue);
      game.disposeProtagonistResources();
      expect(resources.isDisposed, isTrue);
    },
  );
}
