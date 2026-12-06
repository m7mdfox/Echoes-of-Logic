import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/events/game_event_bus.dart';
import '../../data/repositories/asset_world_definition_repository.dart';
import '../../features/exploration/domain/world_definition.dart';
import '../../features/exploration/domain/world_definition_repository.dart';
import '../../game/characters/character_animation_resources_loader.dart';
import '../../game/scene/scene_loader.dart';
import '../../game/world/map_image_loader.dart';
import '../../services/assets/asset_text_source.dart';
import '../loaders/asset_character_animation_resources_loader.dart';
import '../loaders/asset_map_image_loader.dart';
import '../loaders/asset_scene_loader.dart';

/// Single application-scoped channel for engine-to-application events.
///
/// The Flame engine publishes through this bus; UI layers subscribe to it.
/// This keeps the UI from reaching into game components directly.
final gameEventBusProvider = Provider<GameEventBus>((ref) {
  final bus = GameEventBus();
  ref.onDispose(bus.dispose);
  return bus;
});

/// Loads authored world content from the bundled asset pipeline.
///
/// Asset paths and JSON decoding stay behind this contract, so the application
/// layer only ever sees a [WorldDefinition]. Tests override this provider with
/// a fake repository.
final worldDefinitionRepositoryProvider = Provider<WorldDefinitionRepository>(
  (ref) => AssetWorldDefinitionRepository(
    textSource: const RootBundleAssetTextSource(),
  ),
);

/// Loads a world map image from an asset path.
final mapImageLoaderProvider = Provider<MapImageLoader>(
  (ref) => AssetMapImageLoader(),
);

/// The world definition the game screen will play.
///
/// Loading is asynchronous; consumers render their own loading and failure
/// states and never parse content themselves.
///
/// Automatic retries are disabled: bundled content failures are deterministic,
/// so retrying would only delay the visible failure state.
final worldDefinitionProvider = FutureProvider<WorldDefinition>(
  (ref) => ref.watch(worldDefinitionRepositoryProvider).loadWorldDefinition(),
  retry: (retryCount, error) => null,
);

/// Loads a destination scene when the engine switches worlds at runtime.
///
/// The engine only sees the [SceneLoader] contract; asset paths, decoding and
/// image loading stay in the composition layer.
final sceneLoaderProvider = Provider<SceneLoader>(
  (ref) => AssetSceneLoader(
    textSource: const RootBundleAssetTextSource(),
    mapImageLoader: ref.watch(mapImageLoaderProvider),
  ),
);

/// Loads the protagonist's runtime animation resources for the game.
///
/// A plain [Provider] on purpose: the loader itself caches nothing, each load
/// returns a new instance, and the caller owns what it receives. Tests override
/// this provider with a fake loader.
final characterAnimationResourcesLoaderProvider =
    Provider<CharacterAnimationResourcesLoader>(
      (ref) => AssetCharacterAnimationResourcesLoader(),
    );
