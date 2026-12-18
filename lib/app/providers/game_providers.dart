import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/commands/game_command_bus.dart';
import '../../core/commands/movement_gate.dart';
import '../../core/constants/app_constants.dart';
import '../../core/events/game_event_bus.dart';
import '../../data/database/save_database.dart';
import '../../data/repositories/asset_ability_repository.dart';
import '../../data/repositories/asset_dialogue_repository.dart';
import '../../data/repositories/asset_enemy_repository.dart';
import '../../data/repositories/asset_puzzle_repository.dart';
import '../../data/repositories/asset_quest_repository.dart';
import '../../data/repositories/asset_world_definition_repository.dart';
import '../../data/repositories/drift_offline_sync_repository.dart';
import '../../data/repositories/drift_save_repository.dart';
import '../../features/combat/application/combat_controller.dart';
import '../../features/combat/domain/combat_content.dart';
import '../../features/combat/domain/combat_state.dart';
import '../../features/dialogue/domain/dialogue_repository.dart';
import '../../features/exploration/domain/world_definition.dart';
import '../../features/exploration/domain/world_definition_repository.dart';
import '../../features/inventory/domain/item_catalog.dart';
import '../../features/inventory/domain/item_definition.dart';
import '../../features/inventory/domain/item_fixtures.dart';
import '../../features/online/application/auth_controller.dart';
import '../../features/online/application/cloud_sync_controller.dart';
import '../../features/online/application/community_hub_controller.dart';
import '../../features/online/data/http_online_repository.dart';
import '../../features/online/domain/auth_session.dart';
import '../../features/online/domain/online_repository.dart';
import '../../features/puzzles/application/puzzle_controller.dart';
import '../../features/puzzles/domain/puzzle_definition.dart';
import '../../features/puzzles/domain/puzzle_repository.dart';
import '../../features/quests/application/quest_controller.dart';
import '../../features/quests/domain/quest_definition.dart';
import '../../features/quests/domain/quest_repository.dart';
import '../../features/save/domain/save_repository.dart';
import '../../game/characters/character_animation_resources_cache.dart';
import '../../game/characters/character_animation_resources_loader.dart';
import '../../game/scene/scene_loader.dart';
import '../../game/world/map_image_loader.dart';
import '../../services/assets/asset_text_source.dart';
import '../../services/assets/battle_sequence_loader.dart';
import '../../services/assets/enemy_art.dart';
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

/// Single application-scoped channel for UI-to-engine commands.
///
/// Widgets send commands through this bus; the Flame engine subscribes. This
/// keeps Flutter code from reaching into game components.
final gameCommandBusProvider = Provider<GameCommandBus>((ref) {
  final bus = GameCommandBus();
  ref.onDispose(bus.dispose);
  return bus;
});

/// Coordinates player-movement pauses requested by independent overlays.
///
/// Dialogue and inventory pause with their own owner token, so closing one
/// never resumes movement the other still holds paused.
final movementGateProvider = Provider<MovementGate>(
  (ref) => MovementGate(ref.watch(gameCommandBusProvider)),
);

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

/// Local SQLite database holding save data.
///
/// The database opens lazily, so nothing touches the file system until the
/// first query. Tests override this with `SaveDatabase(NativeDatabase.memory())`
/// and `app_boot_test` overrides [saveRepositoryProvider] entirely.
final saveDatabaseProvider = Provider<SaveDatabase>((ref) {
  final database = SaveDatabase.openOnDevice();
  ref.onDispose(database.close);
  return database;
});

/// Persists and restores the local save slot.
final saveRepositoryProvider = Provider<SaveRepository>(
  (ref) => DriftSaveRepository(ref.watch(saveDatabaseProvider)),
);

/// Runtime-selectable base URL for the cloud backend.
///
/// Defaults to [AppConstants.defaultBackendBaseUrl]. The Online Hub updates
/// this at runtime so a physical device can point at a LAN host without a
/// rebuild.
final backendBaseUrlProvider = NotifierProvider<BackendBaseUrl, String>(
  BackendBaseUrl.new,
);

class BackendBaseUrl extends Notifier<String> {
  @override
  String build() => AppConstants.defaultBackendBaseUrl;

  void setUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      state = trimmed;
    }
  }
}

/// Cloud backend repository.
///
/// Rebuilt whenever [backendBaseUrlProvider] changes, so a runtime URL switch
/// takes effect for the next request.
final onlineRepositoryProvider = Provider<OnlineRepository>(
  (ref) => HttpOnlineRepository(baseUrl: ref.watch(backendBaseUrlProvider)),
);

/// Offline sync queue backed by Drift.
final offlineSyncRepositoryProvider = Provider<OfflineSyncRepository>(
  (ref) => DriftOfflineSyncRepository(ref.watch(saveDatabaseProvider)),
);

/// Authenticated cloud session, if any.
final authControllerProvider = NotifierProvider<AuthController, AuthSession?>(
  AuthController.new,
);

/// Cloud sync state and queue flushing.
final cloudSyncControllerProvider =
    NotifierProvider<CloudSyncController, CloudSyncState>(
      CloudSyncController.new,
    );

/// Community hub state.
final communityHubControllerProvider =
    NotifierProvider<CommunityHubController, CommunityHubState>(
      CommunityHubController.new,
    );

/// Authored item definitions used to resolve saved item ids.
///
/// The synchronous fixture catalog mirrors the bundled JSON, so restore and
/// offline boot never depend on an async asset read.
final itemCatalogProvider = Provider<ItemCatalog>(
  (ref) => fallbackItemCatalog(),
);

/// Item definitions available to pickups and the Trader.
final itemDefinitionsProvider = Provider<List<ItemDefinition>>(
  (ref) => fallbackItemDefinitions,
);

/// Loads a world map image from an asset path.
final mapImageLoaderProvider = Provider<MapImageLoader>(
  (ref) => AssetMapImageLoader(),
);

/// Loads authored quest definitions from bundled JSON assets.
final questRepositoryProvider = Provider<QuestRepository>(
  (ref) => AssetQuestRepository(textSource: const RootBundleAssetTextSource()),
);

/// The authored quest content the game screen plays.
///
/// Automatic retries are disabled for the same reason as
/// [worldDefinitionProvider]: bundled content failures are deterministic.
final questDefinitionsProvider = FutureProvider<List<QuestDefinition>>(
  (ref) => ref.watch(questRepositoryProvider).loadQuests(),
  retry: (retryCount, error) => null,
);

/// Loads authored puzzle definitions from bundled JSON assets.
final puzzleRepositoryProvider = Provider<PuzzleRepository>(
  (ref) => AssetPuzzleRepository(textSource: const RootBundleAssetTextSource()),
);

/// The authored puzzle content available in the initial region.
///
/// Automatic retries are disabled because bundled content failures are
/// deterministic.
final puzzleDefinitionsProvider = FutureProvider<List<PuzzleDefinition>>(
  (ref) => ref.watch(puzzleRepositoryProvider).loadPuzzles(),
  retry: (retryCount, error) => null,
);

/// Owns the active puzzle session and its solved puzzle ids.
final puzzleControllerProvider =
    NotifierProvider<PuzzleController, PuzzleState>(PuzzleController.new);

/// Owns the running game's quest progress.
///
/// Application-scoped like the save controller: the HUD watches it, dialogue
/// advances it and `SaveController` reads and resets it.
final questControllerProvider = NotifierProvider<QuestController, QuestState>(
  QuestController.new,
);

/// Owns the active combat encounter, if any.
///
/// `BattleScreen` starts the deterministic debug encounter; `EchoesGame` never
/// subscribes to combat state and the overworld is paused while the battle
/// route is mounted.
final combatControllerProvider =
    NotifierProvider<CombatController, CombatState?>(CombatController.new);

/// Loads authored ability definitions.
final abilityRepositoryProvider = Provider<AbilityRepository>(
  (ref) =>
      AssetAbilityRepository(textSource: const RootBundleAssetTextSource()),
);

/// Loads authored enemy definitions.
final enemyRepositoryProvider = Provider<EnemyRepository>(
  (ref) => AssetEnemyRepository(textSource: const RootBundleAssetTextSource()),
);

/// Combined authored combat content.
///
/// Automatic retries are disabled because bundled content failures are
/// deterministic. Callers fall back to the synchronous fixtures on failure.
final combatContentProvider = FutureProvider<CombatContent>((ref) async {
  final abilities = await ref.watch(abilityRepositoryProvider).loadAbilities();
  final enemies = await ref.watch(enemyRepositoryProvider).loadEnemies();
  return CombatContent(abilities: abilities, enemies: enemies);
}, retry: (retryCount, error) => null);

/// Session-only flag recording whether the Guardian has been recruited.
///
/// Mirrors `EchoesGame.isGuardianRecruited` for UI that cannot reach the
/// engine, such as the battle route. It resets with the application session.
final guardianRecruitedProvider = NotifierProvider<GuardianRecruited, bool>(
  GuardianRecruited.new,
);

class GuardianRecruited extends Notifier<bool> {
  @override
  bool build() => false;

  void setRecruited(bool value) => state = value;
}

/// Resolved overworld enemy placement ids for the running session.
///
/// `GameScreen` mirrors `EchoesGame` outcomes here so `SaveController` can write
/// them without reaching into a Flame component. A restore seeds it again.
final defeatedEnemyPlacementIdsProvider =
    NotifierProvider<DefeatedEnemyPlacementIds, Set<String>>(
      DefeatedEnemyPlacementIds.new,
    );

final collectedPickupIdsProvider =
    NotifierProvider<CollectedPickupIds, Set<String>>(CollectedPickupIds.new);

class CollectedPickupIds extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void add(String pickupId) {
    if (pickupId.trim().isEmpty || state.contains(pickupId)) {
      return;
    }
    state = Set<String>.unmodifiable(<String>{...state, pickupId});
  }

  void replaceAll(Iterable<String> pickupIds) {
    state = Set<String>.unmodifiable(
      pickupIds.where((id) => id.trim().isNotEmpty),
    );
  }

  void clear() {
    state = const <String>{};
  }
}

class DefeatedEnemyPlacementIds extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void add(String placementId) {
    if (placementId.trim().isEmpty || state.contains(placementId)) {
      return;
    }
    state = Set<String>.unmodifiable(<String>{...state, placementId});
  }

  void replaceAll(Iterable<String> placementIds) {
    state = Set<String>.unmodifiable(
      placementIds.where((id) => id.trim().isNotEmpty),
    );
  }

  void clear() {
    state = const <String>{};
  }
}

/// Loads authored dialogue sequences from bundled JSON assets.
final dialogueRepositoryProvider = Provider<DialogueRepository>(
  (ref) =>
      AssetDialogueRepository(textSource: const RootBundleAssetTextSource()),
);

/// The world definition for one region, keyed by region id.
///
/// Loading is asynchronous; consumers render their own loading and failure
/// states and never parse content themselves. Keying by region id is what lets
/// `Continue` start in the region the save was written in.
///
/// Automatic retries are disabled: bundled content failures are deterministic,
/// so retrying would only delay the visible failure state.
final worldDefinitionProvider = FutureProvider.family<WorldDefinition, String>(
  (ref, regionId) => ref
      .watch(worldDefinitionRepositoryProvider)
      .loadWorldDefinition(regionId),
  retry: (retryCount, error) => null,
);

/// Active region identity reported by the engine.
///
/// `null` until the engine has loaded a world. The screen mirrors
/// `RegionChanged` here so saving never records the starting region after a
/// transition.
final currentRegionIdProvider = NotifierProvider<CurrentRegionId, String?>(
  CurrentRegionId.new,
);

/// Mirrors the engine's active region id.
final class CurrentRegionId extends Notifier<String?> {
  @override
  String? build() => null;

  /// Records the region the engine switched to.
  void setRegion(String regionId) => state = regionId;

  /// Forgets the region, used when leaving the world or starting a new game.
  void clear() => state = null;
}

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

/// Loads the battle stage's authored PNG sequences.
///
/// A plain [Provider]: the loader caches nothing and the battle route owns and
/// disposes each returned strip.
final battleSequenceLoaderProvider = Provider<BattleSequenceLoader>(
  (ref) => const AssetBattleSequenceLoader(),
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

/// Decodes each character's art once for the whole application session.
///
/// The battle route reads the protagonist from here instead of decoding a
/// second copy, and starts the decode while the player is still in the
/// overworld so the sprite is ready the moment the battle opens. The cache owns
/// the decoded images and disposes them with the provider scope; consumers get
/// borrowed views they may dispose safely.
final characterAnimationResourcesCacheProvider =
    Provider<CharacterAnimationResourcesCache>((ref) {
      final cache = CharacterAnimationResourcesCache(
        loader: ref.watch(characterAnimationResourcesLoaderProvider),
      );
      ref.onDispose(cache.dispose);
      return cache;
    });

/// Loads encounter enemy art. Tests override this with a pending or stub
/// loader so no real PNG decoding happens in the fake-async zone.
final enemyArtLoaderProvider = Provider<EnemyArtLoader>(
  (ref) => const AssetEnemyArtLoader(),
);
