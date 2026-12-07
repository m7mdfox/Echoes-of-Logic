import 'dart:ui' as ui;

import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition_repository.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/game/world/map_image_loader.dart';
import 'package:echoes_of_logic/ui/screens/game_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubWorldDefinitionRepository implements WorldDefinitionRepository {
  _StubWorldDefinitionRepository(this.definition);
  final WorldDefinition definition;
  @override
  Future<WorldDefinition> loadWorldDefinition(String regionId) async =>
      definition;
}

class _ThrowingMapImageLoader implements MapImageLoader {
  @override
  Future<ui.Image> loadMapImage(String assetPath) async {
    throw StateError('map boom');
  }
}

class _StubCharacterLoader implements CharacterAnimationResourcesLoader {
  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) async =>
      throw StateError('not reached');
}

void main() {
  testWidgets('surfaces an error when the map image fails to load', (
    tester,
  ) async {
    final definition = WorldDefinition(
      id: 'test-world',
      bounds: WorldBounds.centered(width: 100, height: 100),
      spawnPoint: const WorldPoint(x: 0, y: 0),
      backgroundImageAsset: 'assets/maps/regions/pathmere/Village_1.png',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          worldDefinitionRepositoryProvider.overrideWithValue(
            _StubWorldDefinitionRepository(definition),
          ),
          mapImageLoaderProvider.overrideWithValue(_ThrowingMapImageLoader()),
          characterAnimationResourcesLoaderProvider.overrideWithValue(
            _StubCharacterLoader(),
          ),
        ],
        child: const MaterialApp(home: GameScreen()),
      ),
    );

    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('WORLD CONTENT FAILED TO LOAD'), findsOneWidget);
  });
}
