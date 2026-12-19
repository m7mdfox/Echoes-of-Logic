import 'dart:io';

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_step.dart';
import 'package:echoes_of_logic/features/save/application/save_controller.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/game/components/npc_component.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/character_animation_test_support.dart';
import '../support/fake_save_repository.dart';

class _RegionRepository implements WorldDefinitionRepository {
  _RegionRepository(this.definitions);

  final Map<String, WorldDefinition> definitions;
  final List<String> requestedRegionIds = <String>[];

  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async {
    requestedRegionIds.add(regionId);
    final definition = definitions[regionId];
    if (definition == null) {
      throw StateError('unexpected region $regionId');
    }
    return definition;
  }
}

void main() {
  testWidgets('Continue restores the saved region, position and NPCs', (
    tester,
  ) async {
    final village2 = const WorldDefinitionJsonCodec().decode(
      File(pathmereRegionAssetPaths['pathmere_village_2']!).readAsStringSync(),
    );
    final protagonist = (await tester.runAsync(loadProtagonistResources))!;
    final turin = (await tester.runAsync(loadTurinResources))!;
    final aster = (await tester.runAsync(loadAsterResources))!;
    final nia = (await tester.runAsync(loadNiaResources))!;
    final guardian = (await tester.runAsync(loadGuardianResources))!;
    final mapImage = (await tester.runAsync(
      () => loadMapImageAsset(village2.backgroundImageAsset!),
    ))!;

    final eventBus = GameEventBus();
    final commandBus = GameCommandBus();
    final events = <GameEvent>[];
    final subscription = eventBus.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await eventBus.dispose();
      await commandBus.dispose();
    });

    final repository = _RegionRepository(<String, WorldDefinition>{
      'pathmere_village_2': village2,
    });
    final container = ProviderContainer(
      overrides: [
        worldDefinitionRepositoryProvider.overrideWithValue(repository),
        mapImageLoaderProvider.overrideWithValue(StubMapImageLoader(mapImage)),
        characterAnimationResourcesLoaderProvider.overrideWithValue(
          StubCharacterAnimationResourcesLoader([
            protagonist,
            turin,
            aster,
            nia,
            guardian,
          ]),
        ),
        gameEventBusProvider.overrideWithValue(eventBus),
        gameCommandBusProvider.overrideWithValue(commandBus),
        saveRepositoryProvider.overrideWithValue(FakeSaveRepository()),
        questDefinitionsProvider.overrideWith(
          (ref) async => <QuestDefinition>[
            QuestDefinition(
              id: 'pathmere_chapter_1',
              displayName: 'Pathmere',
              steps: <QuestStep>[
                QuestStep(
                  id: 'read_welcome_sign',
                  objective: 'Explore the village',
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    container
        .read(pendingRestoreProvider.notifier)
        .set(
          GameSaveSnapshot(
            schemaVersion: 2,
            slotId: 'primary',
            regionId: 'pathmere_village_2',
            playerX: 0,
            playerY: -100,
            updatedAtUtc: DateTime.utc(2026, 12, 7),
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: GameScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(repository.requestedRegionIds, <String>['pathmere_village_2']);
    expect(container.read(currentRegionIdProvider), 'pathmere_village_2');
    expect(container.read(pendingRestoreProvider), isNull);

    final game = tester
        .widget<GameWidget<EchoesGame>>(find.byType(GameWidget<EchoesGame>))
        .game!;
    expect(game.worldDefinition.id, 'pathmere_village_2');
    expect(game.worldDefinition.spawnPoint.x, closeTo(720, 1e-9));

    final npcs = game.world.children.whereType<NpcComponent>().toList();
    expect(npcs, hasLength(2));

    final positions = events.whereType<PlayerPositionChanged>().toList();
    expect(positions, isNotEmpty);
    expect(positions.last.x, closeTo(0, 1e-4));
    expect(positions.last.y, closeTo(-100, 1e-4));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  });
}
