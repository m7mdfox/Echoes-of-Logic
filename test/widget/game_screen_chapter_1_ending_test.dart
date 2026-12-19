import 'dart:io';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/data/repositories/asset_dialogue_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_puzzle_repository.dart';
import 'package:echoes_of_logic/data/repositories/asset_quest_repository.dart';
import 'package:echoes_of_logic/features/dialogue/application/dialogue_controller.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/puzzles/domain/navigation_station_sequence.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_status.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
import 'package:echoes_of_logic/game/components/puzzle_station_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';
import '../support/navigation_station_solutions.dart';

const _chapter = 'pathmere_chapter_1';
const _repairObjective = 'Repair the Central Navigation Station';
const _promiseObjective = 'Speak with Nia about leaving Pathmere';

class _FileAssetTextSource implements AssetTextSource {
  const _FileAssetTextSource();

  @override
  Future<String> readText(String assetPath) async =>
      File(assetPath).readAsStringSync();
}

Future<ProviderContainer> _continueChapter(
  WidgetTester tester, {
  required SaveQuestEntry progress,
  List<String> solvedPuzzleIds = const [],
}) async {
  tester.view.physicalSize = const Size(1280, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final protagonist = (await tester.runAsync(loadProtagonistResources))!;
  final turin = (await tester.runAsync(loadTurinResources))!;
  const textSource = _FileAssetTextSource();
  final saves = FakeSaveRepository();
  final container = ProviderContainer(
    overrides: [
      worldDefinitionProvider.overrideWith(
        (ref, regionId) async => WorldDefinition(
          id: regionId,
          bounds: WorldBounds.centered(width: 1200, height: 900),
          spawnPoint: const WorldPoint(x: 0, y: 0),
          interactionZones: [
            WorldInteractionZone.puzzle(
              id: 'navigation_station_console',
              puzzleId: navigationStationId,
              promptLabel: 'Repair',
              bounds: WorldBounds(
                left: -17,
                top: -250,
                right: 17,
                bottom: -222,
              ),
            ),
          ],
        ),
      ),
      characterAnimationResourcesLoaderProvider.overrideWithValue(
        StubCharacterAnimationResourcesLoader([protagonist, turin]),
      ),
      questRepositoryProvider.overrideWithValue(
        AssetQuestRepository(textSource: textSource),
      ),
      puzzleRepositoryProvider.overrideWithValue(
        AssetPuzzleRepository(textSource: textSource),
      ),
      dialogueRepositoryProvider.overrideWithValue(
        AssetDialogueRepository(textSource: textSource),
      ),
      saveRepositoryProvider.overrideWithValue(saves),
      offlineSyncRepositoryProvider.overrideWith(
        (ref) => throw StateError('Cloud sync unavailable in this test'),
      ),
    ],
  );
  addTearDown(container.dispose);

  await saves.save(
    GameSaveSnapshot(
      schemaVersion: AppConstants.saveSchemaVersion,
      slotId: AppConstants.primarySaveSlot,
      regionId: 'pathmere_probe',
      playerX: 0,
      playerY: 0,
      updatedAtUtc: DateTime.utc(2026, 12, 5),
      quests: [progress],
      solvedPuzzleIds: solvedPuzzleIds,
    ),
  );
  expect(
    await container.read(saveControllerProvider.notifier).prepareContinue(),
    isTrue,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: GameScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump();
  return container;
}

Future<void> _openStation(
  WidgetTester tester,
  ProviderContainer container,
) async {
  container
      .read(gameEventBusProvider)
      .emit(
        const InteractionAvailable(
          triggerId: 'navigation_station_console',
          puzzleId: navigationStationId,
          promptLabel: 'Repair station',
        ),
      );
  await tester.pump();
  await tester.tap(find.byKey(const Key('interact-button')));
  await tester.pump();
  expect(find.byKey(const Key('puzzle-overlay')), findsOneWidget);
}

Future<void> _closeStation(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('puzzle-close-button')));
  await tester.pump();
  expect(find.byKey(const Key('puzzle-overlay')), findsNothing);
}

PuzzleStationComponent _stationComponent(WidgetTester tester) => tester
    .widget<GameWidget<EchoesGame>>(find.byType(GameWidget<EchoesGame>))
    .game!
    .world
    .children
    .whereType<PuzzleStationComponent>()
    .single;

Future<void> _unmount(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  container.dispose();
}

void main() {
  testWidgets(
    'each circuit saves immediately and only the final circuit repairs the station',
    (tester) async {
      final container = await _continueChapter(
        tester,
        progress: SaveQuestEntry(
          questId: _chapter,
          status: 'active',
          stepIndex: 4,
        ),
      );
      expect(
        container.read(questControllerProvider).activeObjectiveLabel,
        _repairObjective,
      );
      final station = _stationComponent(tester);
      expect(station.isRepaired, isFalse);
      final repairCommands = <MarkPuzzleSolved>[];
      final subscription = container
          .read(gameCommandBusProvider)
          .commands
          .listen((command) {
            if (command is MarkPuzzleSolved) {
              repairCommands.add(command);
            }
          });
      addTearDown(subscription.cancel);
      await _openStation(tester, container);

      final puzzle = container.read(puzzleControllerProvider.notifier);
      final repository = container.read(saveRepositoryProvider);
      for (var index = 0; index < navigationStationPuzzleIds.length; index++) {
        final stage = index + 1;
        final isFinal = stage == navigationStationPuzzleIds.length;
        expect(find.textContaining('STAGE $stage/3'), findsOneWidget);
        for (final (type, row, col, rotation)
            in navigationStationSolutions[index]) {
          puzzle.selectPieceType(type);
          for (var tap = 0; tap <= rotation; tap++) {
            puzzle.tapCell(row, col);
          }
        }
        await tester.pump();
        await tester.tap(find.byKey(const Key('puzzle-submit-button')));
        await tester.pump();

        final saved = await repository.load(AppConstants.primarySaveSlot);
        expect(
          saved!.solvedPuzzleIds,
          unorderedEquals(navigationStationPuzzleIds.take(stage)),
        );
        expect(_stationComponent(tester), same(station));
        expect(station.isRepaired, isFinal);
        expect(
          repairCommands.map((command) => command.puzzleId),
          isFinal ? [navigationStationId] : isEmpty,
        );
        expect(
          container.read(questControllerProvider).activeObjectiveLabel,
          isFinal ? _promiseObjective : _repairObjective,
        );
        expect(
          saved.quests
              .singleWhere((quest) => quest.questId == _chapter)
              .stepIndex,
          isFinal ? 5 : 4,
        );
        expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
        expect(
          find.text('STATION REPAIRED'),
          isFinal ? findsOneWidget : findsNothing,
        );

        if (!isFinal) {
          await tester.tap(find.byKey(const Key('puzzle-next-button')));
          await tester.pump();
          expect(find.byKey(const Key('puzzle-overlay')), findsOneWidget);
          expect(container.read(movementGateProvider).isPaused, isTrue);
        }
      }

      await _closeStation(tester);
      final dialogue = container.read(dialogueControllerProvider).value!;
      expect(dialogue.sequence.id, 'nias_promise');
      expect(find.byKey(const Key('dialogue-overlay')), findsOneWidget);
      final action = find.byKey(const Key('dialogue-action-button'));
      for (var line = 1; line < dialogue.sequence.lines.length; line++) {
        await tester.tap(action);
        await tester.pump();
        expect(
          container.read(questControllerProvider).progressFor(_chapter)!.status,
          QuestStatus.active,
        );
      }
      await tester.tap(action);
      await tester.pump();
      expect(
        container.read(questControllerProvider).progressFor(_chapter)!.status,
        QuestStatus.completed,
      );
      expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
      await _unmount(tester, container);
    },
  );

  testWidgets(
    'Continue keeps the ending available through Nia without playing it automatically',
    (tester) async {
      final container = await _continueChapter(
        tester,
        progress: SaveQuestEntry(
          questId: _chapter,
          status: 'completed',
          stepIndex: 3,
        ),
        solvedPuzzleIds: navigationStationPuzzleIds,
      );

      expect(
        container.read(questControllerProvider).activeObjectiveLabel,
        _promiseObjective,
      );
      expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
      expect(_stationComponent(tester).isRepaired, isTrue);
      await _openStation(tester, container);
      expect(find.text('STATION REPAIRED'), findsOneWidget);
      expect(find.textContaining('STAGE 3/3'), findsOneWidget);
      await _closeStation(tester);
      expect(find.byKey(const Key('dialogue-overlay')), findsNothing);

      container
          .read(gameEventBusProvider)
          .emit(
            const InteractionAvailable(
              triggerId: 'nia_talk',
              dialogueId: 'nia_intro',
              promptLabel: 'Speak with Nia',
            ),
          );
      await tester.pump();
      await tester.tap(find.byKey(const Key('interact-button')));
      await tester.pump();
      expect(
        container.read(dialogueControllerProvider).value?.sequence.id,
        'nias_promise',
      );
      await _unmount(tester, container);
    },
  );

  testWidgets('a partially repaired save resumes at the next circuit', (
    tester,
  ) async {
    final container = await _continueChapter(
      tester,
      progress: SaveQuestEntry(
        questId: _chapter,
        status: 'active',
        stepIndex: 4,
      ),
      solvedPuzzleIds: const [navigationStationId],
    );

    expect(_stationComponent(tester).isRepaired, isFalse);
    await _openStation(tester, container);
    expect(find.textContaining('STAGE 2/3'), findsOneWidget);
    expect(find.text('STATION REPAIRED'), findsNothing);
    await _closeStation(tester);
    expect(find.byKey(const Key('dialogue-overlay')), findsNothing);
    expect(
      container.read(questControllerProvider).activeObjectiveLabel,
      _repairObjective,
    );
    await _unmount(tester, container);
  });
}
