import 'dart:io';
import 'dart:ui' as ui;

import 'package:echoes_of_logic/app/providers/app_providers.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_assets.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/data/repositories/asset_dialogue_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/cutscene/domain/opening_cutscene.dart';
import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/components/player_component.dart';
import 'package:echoes_of_logic/game/cutscene/opening_cutscene_game.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:echoes_of_logic/game/world/map_image_loader.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:echoes_of_logic/ui/screens/opening_cutscene_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

class _FileAssetTextSource implements AssetTextSource {
  const _FileAssetTextSource();

  @override
  Future<String> readText(String assetPath) async =>
      File(assetPath).readAsStringSync();
}

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);

  final WorldDefinition definition;

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

class _QueuedMapImageLoader implements MapImageLoader {
  _QueuedMapImageLoader(this._images);

  final List<ui.Image> _images;
  int calls = 0;

  @override
  Future<ui.Image> loadMapImage(String assetPath) async {
    if (calls >= _images.length) {
      throw StateError('Unexpected map image request: $assetPath');
    }
    final image = _images[calls];
    calls++;
    return image;
  }
}

Future<void> _advanceUntilPhase(
  WidgetTester tester,
  OpeningCutsceneGame game,
  OpeningCutscenePhase target,
) async {
  for (var step = 0; step < 5000 && game.phase != target; step++) {
    game.update(1 / 60);
  }
  expect(game.phase, target);
}

void main() {
  testWidgets(
    'plays charge, portal, arrival, dialogue gate and LEFT walking before cleanup',
    (tester) async {
      final protagonist = (await tester.runAsync(loadProtagonistResources))!;
      final turin = (await tester.runAsync(loadTurinResources))!;
      final background = (await tester.runAsync(
        () => loadMapImageAsset(AppAssets.openingCutsceneBackground),
      ))!;

      var dialogueReady = 0;
      var arrived = 0;
      final game = OpeningCutsceneGame(
        backgroundImage: background,
        protagonistResources: protagonist,
        turinResources: turin,
        onDialogueReady: () => dialogueReady++,
        onArrived: () => arrived++,
      );

      await tester.pumpWidget(
        MaterialApp(home: GameWidget<OpeningCutsceneGame>(game: game)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Initialization: Turin is already present and charging; the portal is
      // closed and the protagonist is still hidden.
      expect(game.isLoaded, isTrue);
      expect(game.phase, OpeningCutscenePhase.turinCharge);
      expect(game.turin!.currentAnimationKey, 'reaction/charge');
      expect(game.turin!.isVisible, isTrue);
      expect(game.protagonist!.isVisible, isFalse);
      expect(game.portal!.openAmount, 0);
      expect(dialogueReady, 0);
      expect(arrived, 0);
      expect(game.beginWalking(), isFalse);

      await _advanceUntilPhase(
        tester,
        game,
        OpeningCutscenePhase.portalOpening,
      );
      expect(game.turin!.currentAnimationKey, 'reaction/charge');
      expect(game.protagonist!.isVisible, isFalse);
      game.update(0.3);
      expect(game.portal!.openAmount, greaterThan(0));
      expect(game.portal!.openAmount, lessThan(1));
      expect(dialogueReady, 0);

      await _advanceUntilPhase(
        tester,
        game,
        OpeningCutscenePhase.protagonistEmerging,
      );
      expect(game.portal!.openAmount, 1);
      expect(game.protagonist!.isVisible, isTrue);
      expect(game.protagonist!.currentAnimationKey, 'idle/down');
      expect(game.beginWalking(), isFalse);

      await _advanceUntilPhase(
        tester,
        game,
        OpeningCutscenePhase.portalClosing,
      );
      expect(game.protagonist!.isVisible, isTrue);
      game.update(0.2);
      expect(game.portal!.openAmount, lessThan(1));
      expect(game.portal!.openAmount, greaterThan(0));

      await _advanceUntilPhase(tester, game, OpeningCutscenePhase.dialogue);
      expect(game.portal!.openAmount, 0);
      expect(dialogueReady, 1);
      expect(game.turin!.currentAnimationKey, 'idle/right');
      expect(game.protagonist!.currentAnimationKey, 'idle/left');

      // Dialogue phase waits for the application; further frames do nothing.
      game.update(5);
      expect(game.phase, OpeningCutscenePhase.dialogue);
      expect(arrived, 0);

      expect(game.beginWalking(), isTrue);
      expect(game.phase, OpeningCutscenePhase.walking);
      expect(game.turin!.currentAnimationKey, 'walk/left');
      expect(game.protagonist!.currentAnimationKey, 'walk/left');
      expect(game.beginWalking(), isFalse);

      final turinStartX = game.turin!.position.x;
      final protagonistStartX = game.protagonist!.position.x;
      game.update(1);
      expect(game.turin!.position.x, lessThan(turinStartX));
      expect(game.protagonist!.position.x, lessThan(protagonistStartX));
      expect(
        game.protagonist!.position.x - game.turin!.position.x,
        closeTo(110, 1e-3),
      );
      expect(arrived, 0);

      await _advanceUntilPhase(tester, game, OpeningCutscenePhase.arrived);
      expect(arrived, 1);
      expect(dialogueReady, 1);
      expect(
        game.turin!.position.x,
        closeTo(OpeningCutsceneTimeline.turinFinalX, 1e-6),
      );
      expect(
        game.protagonist!.position.x,
        closeTo(OpeningCutsceneTimeline.protagonistFinalX, 1e-6),
      );
      expect(game.turin!.currentAnimationKey, 'idle/left');
      expect(game.protagonist!.currentAnimationKey, 'idle/left');
      // Both characters finish on the grass, inside the scene.
      expect(
        game.turin!.position.y - game.turin!.size.y / 2,
        greaterThan(OpeningCutsceneTimeline.grassTop),
      );
      expect(
        game.protagonist!.position.y - game.protagonist!.size.y / 2,
        greaterThan(OpeningCutsceneTimeline.grassTop),
      );
      game.update(2);
      expect(arrived, 1);
      expect(dialogueReady, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(protagonist.isDisposed, isTrue);
      expect(turin.isDisposed, isTrue);
    },
  );

  testWidgets(
    'plays dialogue above the characters and transitions to playable Pathmere',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final villageDefinition = const WorldDefinitionJsonCodec().decode(
        File(
          pathmereRegionAssetPaths['pathmere_village_1']!,
        ).readAsStringSync(),
      );
      final openingImage = (await tester.runAsync(
        () => loadMapImageAsset(AppAssets.openingCutsceneBackground),
      ))!;
      final villageImage = (await tester.runAsync(
        () => loadMapImageAsset(villageDefinition.backgroundImageAsset!),
      ))!;
      final resourceIds = <String>[
        'protagonist',
        'turin',
        'protagonist',
        'turin',
        'guardian',
        'aster',
        'nia',
      ];
      final resources = <CharacterAnimationResources>[];
      for (final id in resourceIds) {
        resources.add(
          (await tester.runAsync(() => loadCharacterResources(id)))!,
        );
      }

      final router = GoRouter(
        initialLocation: AppRoutes.openingCutscene,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.openingCutscene,
            builder: (context, state) => const OpeningCutsceneScreen(),
          ),
          GoRoute(
            path: AppRoutes.game,
            builder: (context, state) => const GameScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = ProviderContainer(
        overrides: [
          worldDefinitionRepositoryProvider.overrideWithValue(
            _StubWorldDefinitionRepository(villageDefinition),
          ),
          mapImageLoaderProvider.overrideWithValue(
            _QueuedMapImageLoader([openingImage, villageImage]),
          ),
          characterAnimationResourcesLoaderProvider.overrideWithValue(
            StubCharacterAnimationResourcesLoader(resources),
          ),
          dialogueRepositoryProvider.overrideWithValue(
            AssetDialogueRepository(textSource: const _FileAssetTextSource()),
          ),
          saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
          offlineSyncRepositoryProvider.overrideWith(
            (ref) => throw StateError('Cloud sync unavailable in this test'),
          ),
          questDefinitionsProvider.overrideWith(
            (ref) async => <QuestDefinition>[],
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      final cutsceneWidget = tester.widget<GameWidget<OpeningCutsceneGame>>(
        find.byType(GameWidget<OpeningCutsceneGame>),
      );
      final game = cutsceneWidget.game!;
      expect(game.isLoaded, isTrue);
      expect(game.phase, OpeningCutscenePhase.turinCharge);

      // Player control is disabled during the cinematic: only cutscene actors
      // exist, with no overworld game, joystick or interact button.
      expect(find.byType(GameWidget<EchoesGame>), findsNothing);
      expect(
        game.camera.viewport.children.whereType<VirtualJoystick>(),
        isEmpty,
      );
      expect(find.byKey(const Key('interact-button')), findsNothing);
      expect(find.byKey(const Key('cutscene-dialogue-overlay')), findsNothing);
      final protagonist = game.protagonist!;
      final turin = game.turin!;
      final initialProtagonistX = protagonist.position.x;

      await _advanceUntilPhase(tester, game, OpeningCutscenePhase.dialogue);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(
        container.read(dialogueControllerProvider).value?.sequence.id,
        OpeningCutsceneTimeline.dialogueId,
      );
      expect(
        find.byKey(const Key('cutscene-dialogue-overlay')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('cutscene-dialogue-speaker')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('cutscene-dialogue-speaker')))
            .data,
        'Protagonist',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('cutscene-dialogue-line')))
            .data,
        'Where... where am I?',
      );

      // The dialogue box sits above the characters' lower grass area.
      final overlayRect = tester.getRect(
        find.byKey(const Key('cutscene-dialogue-overlay')),
      );
      expect(overlayRect.bottom, lessThan(720 * 0.5));
      expect(protagonist.position.x, initialProtagonistX);
      expect(protagonist.position.y, greaterThan(320));

      final lines = container
          .read(dialogueControllerProvider)
          .value!
          .sequence
          .lines;
      final nextButton = find.byKey(const Key('cutscene-dialogue-next-button'));
      for (var index = 1; index < lines.length; index++) {
        expect(tester.widget<FilledButton>(nextButton).onPressed, isNotNull);
        await tester.tap(nextButton);
        await tester.pump();
        expect(
          tester
              .widget<Text>(find.byKey(const Key('cutscene-dialogue-line')))
              .data,
          lines[index],
        );
      }
      expect(find.text('CLOSE'), findsOneWidget);
      await tester.tap(nextButton);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('cutscene-dialogue-overlay')), findsNothing);
      expect(game.phase, OpeningCutscenePhase.walking);
      expect(turin.currentAnimationKey, 'walk/left');
      expect(protagonist.currentAnimationKey, 'walk/left');

      final walkingStartX = protagonist.position.x;
      game.update(1);
      expect(protagonist.position.x, lessThan(walkingStartX));

      await _advanceUntilPhase(tester, game, OpeningCutscenePhase.arrived);
      expect(container.read(openingCutsceneCompletedProvider), isFalse);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      expect(container.read(openingCutsceneCompletedProvider), isTrue);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AppRoutes.game,
      );
      final gameScreen = find.byType(GameScreen);
      expect(gameScreen, findsOneWidget);
      final overworldWidget = tester.widget<GameWidget<EchoesGame>>(
        find.byType(GameWidget<EchoesGame>),
      );
      final overworld = overworldWidget.game!;
      expect(overworld.isLoaded, isTrue);
      expect(
        overworld.camera.viewport.children.whereType<VirtualJoystick>(),
        hasLength(1),
      );
      final player = overworld.world.children
          .whereType<PlayerComponent>()
          .single;
      expect(player.position.x, closeTo(villageDefinition.spawnPoint.x, 1e-4));
      expect(player.position.y, closeTo(villageDefinition.spawnPoint.y, 1e-4));
      expect(container.read(movementGateProvider).isPaused, isFalse);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.byType(OpeningCutsceneScreen), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
