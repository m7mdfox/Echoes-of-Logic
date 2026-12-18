import 'dart:async';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/loaders/asset_scene_loader.dart';
import '../../app/providers/app_providers.dart';
import '../../app/providers/debug_providers.dart';
import '../../app/providers/game_providers.dart';
import '../../core/commands/game_command.dart';
import '../../core/constants/app_routes.dart';
import '../../core/errors/app_failure.dart';
import '../../core/events/game_event.dart';
import '../../data/repositories/asset_world_definition_repository.dart';
import '../../features/combat/domain/combat_content.dart';
import '../../features/combat/domain/combat_fixtures.dart';
import '../../features/combat/domain/combat_phase.dart';
import '../../features/dialogue/application/dialogue_controller.dart';
import '../../features/exploration/domain/world_definition.dart';
import '../../features/exploration/domain/world_point.dart';
import '../../features/inventory/application/inventory_controller.dart';
import '../../features/inventory/domain/inventory_stack.dart';
import '../../features/puzzles/application/puzzle_controller.dart';
import '../../features/puzzles/domain/navigation_station_sequence.dart';
import '../../features/quests/application/quest_controller.dart';
import '../../features/quests/domain/quest_definition.dart';
import '../../features/quests/domain/quest_progress.dart';
import '../../features/quests/domain/quest_status.dart';
import '../../features/save/application/save_controller.dart';
import '../../features/save/domain/game_save_snapshot.dart';
import '../../features/settings/application/settings_controller.dart';
import '../../features/shop/application/shop_controller.dart';
import '../../game/characters/character_animation_resources.dart';
import '../../game/echoes_game.dart';
import '../../services/audio/shop_soundtrack.dart';
import '../overlays/debug_qa_overlay.dart';
import '../overlays/dialogue_overlay.dart';
import '../overlays/inventory_overlay.dart';
import '../overlays/overworld_hud_overlay.dart';
import '../overlays/puzzle_overlay.dart';
import '../overlays/settings_overlay.dart';
import '../overlays/shop_overlay.dart';
import '../theme/app_theme.dart';

enum _EngineLifecycle { starting, ready, failed }

const _chapterOneQuestId = 'pathmere_chapter_1';
const _repairStationStepId = 'repair_navigation_station';
const _niasPromiseStepId = 'hear_nias_promise';
const _niasPromiseDialogueId = 'nias_promise';

/// Hosts the Flame engine inside Flutter and owns the screen-level lifecycle.
///
/// The world definition is loaded through the application providers before the
/// engine is constructed. Loading and content failures are rendered here; the
/// engine itself is built only from a ready [WorldDefinition]. The widget never
/// reaches into Flame components.
class GameScreen extends ConsumerWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final definition = ref.watch(
      worldDefinitionProvider(ref.watch(initialRegionIdProvider)),
    );

    return Scaffold(
      backgroundColor: AppColors.voidBlack,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: definition.when(
              loading: () => const _WorldLoadingView(),
              error: (error, stackTrace) => _WorldErrorView(
                detail: error is AppFailure ? error.message : null,
              ),
              data: (world) => _WorldGameView(
                key: ValueKey<String>(world.id),
                definition: world,
              ),
            ),
          ),
          const SafeArea(
            child: Align(alignment: Alignment.topLeft, child: _BackButton()),
          ),
        ],
      ),
    );
  }
}

/// Hosts the engine for one loaded definition and tracks engine lifecycle
/// events until it is disposed.
class _WorldGameView extends ConsumerStatefulWidget {
  const _WorldGameView({super.key, required this.definition});

  /// The definition this view plays; the definition is loaded once by the
  /// provider, so this state keeps it for the screen's lifetime.
  final WorldDefinition definition;

  @override
  ConsumerState<_WorldGameView> createState() => _WorldGameViewState();
}

class _WorldGameViewState extends ConsumerState<_WorldGameView>
    with WidgetsBindingObserver {
  StreamSubscription<GameEvent>? _eventSubscription;
  _EngineLifecycle _lifecycle = _EngineLifecycle.starting;
  InteractionAvailable? _activeInteraction;
  bool _guardianDialoguePending = false;

  // Live region labels reported by the engine. `null` until the first
  // `RegionChanged` arrives, so the authored starting definition is used until
  // then; afterwards they follow the world the player is really in.
  String? _liveDisplayName;
  String? _liveObjectiveLabel;

  /// Whether an overworld encounter has already sent the player to the battle
  /// route. The engine reports one contact per engagement, but a second event
  /// must never stack a second battle route.
  bool _encounterInFlight = false;

  /// Authored combat content, loaded beside the world. A missing value falls
  /// back to the synchronous fixtures so an encounter never waits on assets.
  CombatContent? _combatContent;

  Object? _resourceError;
  bool _resourcesLoading = true;

  // The engine this state created, kept so `dispose` can release protagonist
  // resources for a game that never reached a `GameWidget`.
  EchoesGame? _game;
  late final DialogueController _dialogueController;
  bool _dialogueOpen = false;
  late final InventoryController _inventoryController;
  bool _inventoryOpen = false;
  late final PuzzleController _puzzleController;
  bool _puzzleOpen = false;
  bool _navigationStationJustSolved = false;
  late final ShopController _shopController;
  bool _shopOpen = false;

  /// The soundtrack instance started for the open shop, kept so [dispose] can
  /// stop it without reading a provider after unmount.
  ShopSoundtrack? _activeShopSoundtrack;
  bool _settingsOpen = false;
  bool _debugQaOpen = false;
  String? _debugQaMessage;
  final FocusNode _shortcutFocus = FocusNode(debugLabel: 'overworld-shortcuts');
  late final PlayerPositionTracker _positionTracker;
  late final QuestController _questController;

  /// Snapshot this session restores, read once so later navigation cannot
  /// change the starting state of an already running world.
  GameSaveSnapshot? _pendingRestore;

  /// Set when the restored save had the Guardian in the party.
  ///
  /// The engine is told to recruit her once it reports `GameReady`, so a
  /// continued session keeps the same party instead of asking the player to
  /// talk to her again.
  bool _guardianRestorePending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dialogueController = ref.read(dialogueControllerProvider.notifier);
    _inventoryController = ref.read(inventoryControllerProvider.notifier);
    _shopController = ref.read(shopControllerProvider.notifier);
    _puzzleController = ref.read(puzzleControllerProvider.notifier);
    _positionTracker = ref.read(playerPositionProvider.notifier);
    _questController = ref.read(questControllerProvider.notifier);
    final restore = ref.read(pendingRestoreProvider);
    _pendingRestore = restore;
    _guardianRestorePending =
        restore?.partyMemberIds.contains(GameSaveSnapshot.guardianMemberId) ??
        false;
    if (restore != null) {
      // Provider writes during initState are illegal, so seed the mirror and
      // clear the one-shot snapshot after this build completes.
      Future<void>.microtask(() {
        if (!mounted) {
          return;
        }
        ref
            .read(defeatedEnemyPlacementIdsProvider.notifier)
            .replaceAll(restore.defeatedEnemyIds);
        ref
            .read(collectedPickupIdsProvider.notifier)
            .replaceAll(restore.collectedPickupIds);
        _puzzleController.replaceSolvedIds(restore.solvedPuzzleIds.toSet());
        ref
            .read(guardianRecruitedProvider.notifier)
            .setRecruited(
              restore.partyMemberIds.contains(
                GameSaveSnapshot.guardianMemberId,
              ),
            );
        ref.read(pendingRestoreProvider.notifier).clear();
      });
    }
    unawaited(_loadCombatContent());
    _loadResources();
  }

  /// Writes the current progress once the app leaves the foreground.
  ///
  /// The process can be killed while it is paused, so an interruption must not
  /// lose the last interactions. The save runs on the shared write queue, so it
  /// can never overlap the write that is already running.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(ref.read(saveControllerProvider.notifier).flushAutosave());
    }
  }

  /// Schedules an automatic save after [delay].
  ///
  /// The controller coalesces bursts and skips writes whose content did not
  /// change, so every meaningful interaction can report itself directly.
  void _autosave([Duration delay = SaveController.autosaveDebounce]) {
    if (!mounted) {
      return;
    }
    unawaited(
      ref.read(saveControllerProvider.notifier).requestAutosave(delay: delay),
    );
  }

  Future<void> _loadCombatContent() async {
    try {
      final content = await ref.read(combatContentProvider.future);
      if (mounted) {
        _combatContent = content;
      }
    } catch (_) {
      // Synchronous fixtures remain the deterministic fallback.
    }
  }

  Future<void> _loadResources() async {
    try {
      final loader = ref.read(characterAnimationResourcesLoaderProvider);
      final mapLoader = ref.read(mapImageLoaderProvider);
      // Ownership before transfer: this state owns the returned resources and
      // must release them on every path that does not hand them to the game.
      ui.Image? mapImage;
      if (widget.definition.backgroundImageAsset != null) {
        mapImage = await mapLoader.loadMapImage(
          widget.definition.backgroundImageAsset!,
        );
        if (!mounted) {
          mapImage.dispose();
          return;
        }
      }

      final protagonistResources = await loader.loadCharacter('protagonist');

      if (!mounted) {
        mapImage?.dispose();
        protagonistResources.dispose();
        return;
      }

      CharacterAnimationResources? turinResources;
      try {
        turinResources = await loader.loadCharacter('turin');
      } catch (_) {
        mapImage?.dispose();
        protagonistResources.dispose();
        rethrow;
      }

      if (!mounted) {
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        return;
      }

      final npcResources = <String, CharacterAnimationResources>{};
      try {
        // A transition can enter any region in the Pathmere catalog, so the
        // NPCs those regions place are preloaded alongside the starting
        // region's own placements. Probe worlds outside the catalog keep
        // loading exactly what they declare.
        final inPathmereCatalog = pathmereRegionAssetPaths.containsKey(
          widget.definition.id,
        );
        final characterIds = <String>{
          ...widget.definition.npcPlacements.map(
            (placement) => placement.characterId,
          ),
          if (inPathmereCatalog) ...pathmereNpcCharacterIds,
        };
        for (final characterId in characterIds) {
          npcResources[characterId] = await loader.loadCharacter(characterId);
        }
      } catch (_) {
        for (final resources in npcResources.values) {
          resources.dispose();
        }
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        rethrow;
      }

      final guardianResources = npcResources['guardian'];

      if (!mounted) {
        for (final resources in npcResources.values) {
          resources.dispose();
        }
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        return;
      }

      // Ownership transfer point.
      final eventBus = ref.read(gameEventBusProvider);
      final commandBus = ref.read(gameCommandBusProvider);
      final restore = _pendingRestore;
      if (restore != null) {
        _restoreInventory(restore);
      }
      final EchoesGame game;
      try {
        game = EchoesGame(
          eventBus: eventBus,
          commandBus: commandBus,
          worldDefinition: widget.definition,
          protagonistResources: protagonistResources,
          turinResources: turinResources,
          guardianResources: guardianResources,
          npcResources: npcResources,
          worldMapImage: mapImage,
          initialPlayerPosition: restore == null
              ? null
              : WorldPoint(x: restore.playerX, y: restore.playerY),
          initialDefeatedEnemyIds:
              restore?.defeatedEnemyIds ?? const <String>[],
          initialCollectedPickupIds:
              restore?.collectedPickupIds ?? const <String>[],
          initialSolvedPuzzleIds:
              restore?.solvedPuzzleIds ??
              ref.read(puzzleControllerProvider).solvedPuzzleIds,
          sceneLoader: ref.read(sceneLoaderProvider),
          sceneLinks: pathmereSceneLinks,
        );
      } catch (_) {
        mapImage?.dispose();
        protagonistResources.dispose();
        turinResources.dispose();
        guardianResources?.dispose();
        for (final resources in npcResources.values) {
          resources.dispose();
        }
        rethrow;
      }

      _game = game;
      _eventSubscription = eventBus.events.listen(_onGameEvent);
      // Quest content is not required to build the engine; load it afterwards
      // so a slow or failing quest asset never blocks the world, and seed the
      // controller once it resolves. Failures are swallowed here because the
      // world is already playable and the HUD keeps its authored fallback.
      ref.read(questDefinitionsProvider.future).then((definitions) {
        if (!mounted) {
          return;
        }
        _initializeQuests(definitions);
      });
      setState(() {
        _resourcesLoading = false;
      });
    } catch (error) {
      // Anything already transferred is released through the game's own API;
      // resources this state still owned were released where they were created.
      _game?.disposeProtagonistResources();
      _game?.disposeTurinResources();
      _game?.disposeGuardianResources();
      _game?.disposeNpcResources();
      _game?.disposeWorldMapImage();
      _game = null;
      if (!mounted) {
        return;
      }
      setState(() {
        _resourceError = error;
        _resourcesLoading = false;
      });
    }
  }

  /// Seeds quest progress from content plus any pending restore.
  ///
  /// Restored entries are applied through `QuestController.initialize`, which
  /// drops quests or step indexes the content no longer contains, and the
  /// initial Chapter 1 quest becomes active when no restored progress exists.
  void _initializeQuests(List<QuestDefinition> definitions) {
    final restore = _pendingRestore;
    final restored = <QuestProgress>[];
    if (restore != null) {
      final repairIndex = definitions
          .where((quest) => quest.id == _chapterOneQuestId)
          .firstOrNull
          ?.steps
          .indexWhere((step) => step.id == _repairStationStepId);
      for (final entry in restore.quests) {
        final status = QuestStatus.values.byName(entry.status);
        // Older Chapter 1 saves ended at the Warden, just before the repair.
        final resumeAtRepair =
            entry.questId == _chapterOneQuestId &&
            status == QuestStatus.completed &&
            repairIndex != null &&
            repairIndex > 0 &&
            entry.stepIndex == repairIndex - 1;
        restored.add(
          QuestProgress(
            questId: entry.questId,
            status: resumeAtRepair ? QuestStatus.active : status,
            stepIndex: resumeAtRepair ? repairIndex : entry.stepIndex,
          ),
        );
      }
    }
    _questController.initialize(definitions, restoredProgress: restored);
    _recordNavigationRepair();
  }

  void _recordNavigationRepair() {
    if (ref.read(puzzleControllerProvider).navigationStationAllSolved) {
      _questController.recordObjective(
        _chapterOneQuestId,
        _repairStationStepId,
      );
    }
  }

  void _onPuzzleChanged(PuzzleState? previous, PuzzleState next) {
    final puzzleId = next.activePuzzle?.id;
    if (!next.isOpen) {
      _navigationStationJustSolved = false;
    } else if (next.navigationStationStage != null &&
        next.submitAttempted &&
        next.isCurrentPuzzleSolved &&
        previous?.solvedPuzzleIds.contains(puzzleId) == false) {
      if (next.navigationStationAllSolved) {
        _navigationStationJustSolved = true;
        ref
            .read(gameCommandBusProvider)
            .send(const MarkPuzzleSolved(navigationStationId));
        _recordNavigationRepair();
      }
      unawaited(ref.read(saveControllerProvider.notifier).flushAutosave());
    }
  }

  bool get _niasPromiseIsCurrent {
    final quests = ref.read(questControllerProvider);
    final progress = quests.progressFor(_chapterOneQuestId);
    return progress != null &&
        progress.status == QuestStatus.active &&
        ref.read(puzzleControllerProvider).navigationStationAllSolved &&
        quests.definitions.any(
          (quest) =>
              quest.id == _chapterOneQuestId &&
              quest.steps[progress.stepIndex].id == _niasPromiseStepId,
        );
  }

  void _closePuzzle() {
    final openPromise = _navigationStationJustSolved && _niasPromiseIsCurrent;
    _puzzleController.close();
    if (openPromise) {
      unawaited(_dialogueController.open(_niasPromiseDialogueId));
    }
  }

  /// Restores the saved bag, keeping only items the catalog can resolve.
  void _restoreInventory(GameSaveSnapshot snapshot) {
    final catalog = ref.read(itemCatalogProvider);
    final stacks = <InventoryStack>[];
    for (final entry in snapshot.inventoryItems) {
      final item = catalog.itemFor(entry.itemId);
      if (item != null) {
        stacks.add(InventoryStack(item: item, quantity: entry.quantity));
      }
    }
    _inventoryController.replaceAll(stacks, coins: snapshot.coins);
  }

  void _advanceDialogue() {
    final session = ref.read(dialogueControllerProvider).value;
    final completesGuardian =
        _guardianDialoguePending &&
        session != null &&
        session.isLastLine &&
        session.sequence.id == 'guardian_intro';
    if (session != null && session.isLastLine) {
      switch (session.sequence.id) {
        case 'aster_intro':
          _awardKeyItem('holographic_map_device');
        case 'nia_intro':
          _awardKeyItem('nias_handmade_map');
      }
    }
    ref.read(dialogueControllerProvider.notifier).advance();
    if (completesGuardian) {
      _guardianDialoguePending = false;
      ref.read(gameCommandBusProvider).send(const RecruitGuardian());
      ref.read(guardianRecruitedProvider.notifier).setRecruited(true);
    }
    // A finished conversation is story progress: the reward, recruitment or
    // quest step it unlocked must survive an exit right after it closes.
    if (completesGuardian || (session != null && session.isLastLine)) {
      _autosave();
    }
  }

  /// Runs the Interact action for [interaction].
  ///
  /// A scene zone asks the engine to change world, so the engine stays the only
  /// owner of transitions; a dialogue zone opens its sequence here. The prompt
  /// is not cleared locally: the engine reports `InteractionUnavailable` when
  /// the zone is left or the world is swapped.
  void _activateInteraction(InteractionAvailable interaction) {
    if (interaction.isItemPickup) {
      final itemId = interaction.itemId!;
      final item = ref.read(itemCatalogProvider).itemFor(itemId);
      if (item != null &&
          !ref.read(inventoryControllerProvider).contains(itemId)) {
        _inventoryController.add(item);
      }
      ref.read(collectedPickupIdsProvider.notifier).add(interaction.triggerId);
      ref
          .read(gameCommandBusProvider)
          .send(CollectItemPickup(pickupId: interaction.triggerId));
      _autosave();
      if (item != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Collected ${item.name}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }
    if (interaction.triggerId == 'pathmere_trader_shop') {
      _openShop();
      return;
    }
    if (interaction.isSceneTransition) {
      ref
          .read(gameCommandBusProvider)
          .send(ActivateInteractionZone(triggerId: interaction.triggerId));
      return;
    }
    if (interaction.isPuzzle) {
      unawaited(
        interaction.triggerId == 'navigation_station_console'
            ? _puzzleController.openNavigationStation()
            : _puzzleController.open(interaction.puzzleId!),
      );
      return;
    }
    final dialogueId = interaction.dialogueId;
    if (dialogueId == null) {
      return;
    }
    if (interaction.triggerId == 'guardian_talk') {
      // Recruitment happens only after the dialogue finishes; see
      // [_advanceDialogue].
      _guardianDialoguePending = true;
    }
    unawaited(
      _dialogueController.open(
        dialogueId == 'nia_intro' && _niasPromiseIsCurrent
            ? _niasPromiseDialogueId
            : dialogueId,
      ),
    );
  }

  void _awardKeyItem(String itemId) {
    final inventory = ref.read(inventoryControllerProvider);
    if (inventory.contains(itemId)) {
      return;
    }
    final item = ref.read(itemCatalogProvider).itemFor(itemId);
    if (item != null) {
      _inventoryController.add(item);
    }
  }

  void _openSettings() {
    if (_settingsOpen) {
      return;
    }
    ref.read(movementGateProvider).pause(this);
    setState(() => _settingsOpen = true);
  }

  void _closeSettings() {
    if (!_settingsOpen) {
      return;
    }
    ref.read(movementGateProvider).resume(this);
    setState(() => _settingsOpen = false);
  }

  KeyEventResult _onShortcut(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        _debugQaOpen ||
        _settingsOpen ||
        _shopOpen ||
        _inventoryOpen ||
        _puzzleOpen ||
        _dialogueOpen) {
      return KeyEventResult.ignored;
    }
    final settings = ref.read(settingsControllerProvider);
    final key = event.logicalKey;
    if (key == settings.interactKey && _activeInteraction != null) {
      _activateInteraction(_activeInteraction!);
      return KeyEventResult.handled;
    }
    if (key == settings.inventoryKey) {
      if (ref.read(inventoryControllerProvider).isOpen) {
        _inventoryController.close();
      } else {
        _inventoryController.open();
      }
      return KeyEventResult.handled;
    }
    if (key == settings.pauseKey) {
      _openSettings();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _runDebugCommand(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return;
    }
    final command = parts.first;
    final argument = parts.length > 1 ? parts[1] : '';
    if (command == '/give') {
      final item = ref.read(itemCatalogProvider).itemFor(argument);
      if (item == null) {
        setState(() => _debugQaMessage = 'Unknown item: $argument');
        return;
      }
      _inventoryController.add(item);
      setState(() => _debugQaMessage = 'Gave ${item.name}.');
      return;
    }
    if (command == '/encounter') {
      final content = _combatContent;
      final started = ref
          .read(combatControllerProvider.notifier)
          .startEncounterById(
            argument,
            guardianRecruited: ref.read(guardianRecruitedProvider),
            enemy: content?.enemyById(argument),
            skills: content?.skillsWithBasicStrike(pathmereBasicStrike),
          );
      if (!started) {
        setState(() => _debugQaMessage = 'Unknown enemy: $argument');
        return;
      }
      setState(() => _debugQaOpen = false);
      unawaited(context.push(AppRoutes.battle));
      return;
    }
    setState(
      () => _debugQaMessage = 'Commands: /give <itemId>, /encounter <enemyId>',
    );
  }

  void _debugWarp(String regionId) {
    final target = regionId == 'asters_house'
        ? 'pathmere_aster_house'
        : regionId;
    ref.read(initialRegionIdProvider.notifier).warp(target);
    setState(() => _debugQaOpen = false);
  }

  /// Opens the Pathmere shop and starts its music.
  ///
  /// The shop controller pauses movement, and its own provider state drives
  /// the overlay, so this widget keeps no duplicate open flag.
  void _openShop() {
    if (_shopOpen) {
      return;
    }
    final soundtrack = ref.read(shopSoundtrackProvider);
    _activeShopSoundtrack = soundtrack;
    unawaited(_shopController.open());
    unawaited(soundtrack.start());
  }

  /// Closes the shop, stops its music and lets the player walk again.
  void _closeShop() {
    if (!_shopOpen) {
      return;
    }
    _shopController.close();
    final soundtrack = _activeShopSoundtrack;
    _activeShopSoundtrack = null;
    if (soundtrack != null) {
      unawaited(soundtrack.stop());
    }
  }

  void _onGameEvent(GameEvent event) {
    if (!mounted) {
      return;
    }

    switch (event) {
      case GameReady():
        if (_lifecycle != _EngineLifecycle.ready) {
          setState(() => _lifecycle = _EngineLifecycle.ready);
        }
        if (_guardianRestorePending) {
          _guardianRestorePending = false;
          ref.read(gameCommandBusProvider).send(const RecruitGuardian());
        }
      case GameLoadFailed():
        if (_lifecycle != _EngineLifecycle.failed) {
          setState(() => _lifecycle = _EngineLifecycle.failed);
        }
      case InteractionAvailable():
        setState(() => _activeInteraction = event);
      case InteractionUnavailable():
        if (_activeInteraction?.triggerId == event.triggerId) {
          setState(() => _activeInteraction = null);
        }
      case PlayerPositionChanged():
        _positionTracker.record(event.x, event.y);
        // The player's resting spot is part of the save. The long debounce means
        // walking writes nothing until the player actually stops, and a pause or
        // exit still flushes the latest position.
        _autosave(const Duration(seconds: 3));
      case RegionChanged():
        ref.read(currentRegionIdProvider.notifier).setRegion(event.regionId);
        setState(() {
          _liveDisplayName = event.displayName;
          _liveObjectiveLabel = event.objectiveLabel;
        });
        // Entering or leaving a building is a location change worth keeping.
        _autosave(const Duration(milliseconds: 800));
      case EnemyEncounterTriggered():
        unawaited(_startOverworldEncounter(event));
      case ItemCollected():
      case DodgeCompleted():
        break;
    }
  }

  /// Opens the battle an overworld contact asked for, then resolves the enemy.
  ///
  /// The encounter content is resolved through the registry before the route is
  /// pushed, so an unknown enemy id never opens a battle. A victory or a spare
  /// removes the overworld enemy for the session; anything else (a loss, or
  /// backing out of the route) leaves it in place and re-arms it so it only
  /// triggers again once the player steps clear.
  Future<void> _startOverworldEncounter(EnemyEncounterTriggered event) async {
    if (_encounterInFlight) {
      return;
    }
    _encounterInFlight = true;

    // Battle routes require a GoRouter ancestor (always present in the real
    // app). Widget tests that mount GameScreen without one still exercise the
    // restore/spawn paths; resolve the enemy as not defeated instead of
    // crashing so those tests stay focused on their own behaviour.
    if (GoRouter.maybeOf(context) == null) {
      _resolveEncounter(event.placementId, defeated: false);
      return;
    }

    final isBoss = event.enemyId == 'pathmere_boss';
    if (isBoss) {
      final finished = await _dialogueController.openAndWait(
        'axiom_warden_intro',
      );
      if (!mounted) {
        return;
      }
      if (!finished) {
        _resolveEncounter(event.placementId, defeated: false);
        return;
      }
    }

    final content = _combatContent;
    final contentEnemy = content?.enemyById(event.enemyId);
    final contentSkills = content?.skillsWithBasicStrike(pathmereBasicStrike);
    final started = ref
        .read(combatControllerProvider.notifier)
        .startEncounterById(
          event.enemyId,
          guardianRecruited: ref.read(guardianRecruitedProvider),
          enemy: contentEnemy,
          skills: contentSkills,
        );
    if (!started) {
      _resolveEncounter(event.placementId, defeated: false);
      return;
    }

    final outcome = await context.push<CombatPhase>(AppRoutes.battle);
    _encounterInFlight = false;
    if (!mounted) {
      return;
    }
    final resolved =
        outcome == CombatPhase.victory || outcome == CombatPhase.spared;
    if (resolved) {
      ref
          .read(defeatedEnemyPlacementIdsProvider.notifier)
          .add(event.placementId);
      if (isBoss) {
        _questController.recordObjective(
          _chapterOneQuestId,
          'defeat_axiom_warden',
        );
        _recordNavigationRepair();
      }
      // A finished battle removed (or spared) the enemy for good.
      _autosave();
    }
    _resolveEncounter(event.placementId, defeated: resolved);
  }

  /// Sends the engine's resolution and clears the in-flight guard.
  void _resolveEncounter(String placementId, {required bool defeated}) {
    _encounterInFlight = false;
    ref
        .read(gameCommandBusProvider)
        .send(
          ResolveOverworldEnemy(placementId: placementId, defeated: defeated),
        );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Provider state cannot be modified during unmount. Schedule cleanup after
    // the frame; the controller ignores late loads after `close`. When no
    // dialogue is open this does nothing, so ordinary navigation is unchanged.
    if (_dialogueOpen) {
      final controller = _dialogueController;
      Future<void>.microtask(controller.close);
    }
    // Same pattern for the inventory: releasing its movement pause cannot run
    // during unmount, so it is scheduled after the frame.
    if (_inventoryOpen) {
      final inventoryController = _inventoryController;
      Future<void>.microtask(inventoryController.close);
    }
    if (_puzzleOpen) {
      final puzzleController = _puzzleController;
      Future<void>.microtask(puzzleController.close);
    }
    if (_shopOpen) {
      final shopController = _shopController;
      final soundtrack = _activeShopSoundtrack;
      Future<void>.microtask(shopController.close);
      if (soundtrack != null) {
        Future<void>.microtask(soundtrack.stop);
      }
    }
    if (_settingsOpen) {
      final gate = ref.read(movementGateProvider);
      Future<void>.microtask(() => gate.resume(this));
    }
    _shortcutFocus.dispose();
    Future<void>.microtask(_positionTracker.clear);
    _eventSubscription?.cancel();
    // Reaches only a game that never got a `GameWidget`. In the normal path the
    // game widget is already disposed here — children unmount before their
    // parent — and Flame 1.35.1 removes the game then
    // (`game_widget.dart:305-307`), so its `onRemove` already released the
    // resources and this call is a no-op.
    _game?.disposeProtagonistResources();
    _game?.disposeTurinResources();
    _game?.disposeGuardianResources();
    _game?.disposeNpcResources();
    _game?.disposeWorldMapImage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_resourcesLoading) {
      return const ColoredBox(
        color: AppColors.voidBlack,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_resourceError != null) {
      return _WorldErrorView(
        detail: _resourceError is AppFailure
            ? (_resourceError as AppFailure).message
            : null,
      );
    }
    final game = _game!;
    final dialogue = ref.watch(dialogueControllerProvider);
    final dialogueVisible =
        dialogue.isLoading || dialogue.hasError || dialogue.value != null;
    _dialogueOpen = dialogueVisible;
    final inventory = ref.watch(inventoryControllerProvider);
    final inventoryOpen = inventory.isOpen;
    _inventoryOpen = inventoryOpen;
    final puzzle = ref.watch(puzzleControllerProvider);
    ref.listen<PuzzleState>(puzzleControllerProvider, _onPuzzleChanged);
    final puzzleOpen = puzzle.isOpen;
    _puzzleOpen = puzzleOpen;
    final shop = ref.watch(shopControllerProvider);
    final shopOpen = shop.isOpen;
    _shopOpen = shopOpen;
    final saveStatus = ref.watch(saveControllerProvider);
    final questState = ref.watch(questControllerProvider);
    // Quest steps and the bag are the progress a CONTINUE must not lose, so a
    // change in either schedules a save. The controller skips unchanged writes.
    ref.listen<QuestState>(questControllerProvider, (previous, next) {
      _autosave();
    });
    ref.listen<InventoryState>(inventoryControllerProvider, (previous, next) {
      _autosave();
    });
    final stock = ref
        .watch(itemDefinitionsProvider)
        .where((item) => item.price > 0)
        .toList(growable: false);
    final activeInteraction = _activeInteraction;
    final invincible = ref.watch(debugInvincibilityProvider);
    return Focus(
      focusNode: _shortcutFocus,
      autofocus: true,
      onKeyEvent: _onShortcut,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GameWidget<EchoesGame>(
              game: game,
              loadingBuilder: (context) => const ColoredBox(
                color: AppColors.voidBlack,
                child: Center(child: CircularProgressIndicator()),
              ),
              errorBuilder: (context, error) => const _EngineErrorView(),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _EngineStatusIndicator(lifecycle: _lifecycle),
              ),
            ),
          ),
          if (kDebugMode)
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 64, left: 12),
                  child: Row(
                    children: <Widget>[
                      OutlinedButton(
                        key: const Key('debug-battle-button'),
                        onPressed: () {
                          ref
                              .read(combatControllerProvider.notifier)
                              .startDebugEncounter(
                                guardianRecruited: ref.read(
                                  guardianRecruitedProvider,
                                ),
                              );
                          context.push(AppRoutes.battle);
                        },
                        child: const Text('TEST BATTLE'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        key: const Key('debug-qa-button'),
                        onPressed: () =>
                            setState(() => _debugQaOpen = !_debugQaOpen),
                        child: const Text('QA DEBUG'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!dialogueVisible &&
              !inventoryOpen &&
              !shopOpen &&
              !puzzleOpen &&
              !_settingsOpen &&
              !_debugQaOpen)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, right: 24),
                  child: OverworldHudOverlay(
                    displayName:
                        _liveDisplayName ?? widget.definition.displayName,
                    objectiveLabel:
                        _liveObjectiveLabel ?? widget.definition.objectiveLabel,
                    activeObjectiveLabel: questState.activeObjectiveLabel,
                    onOpenInventory: _inventoryController.open,
                    onOpenSettings: _openSettings,
                  ),
                ),
              ),
            ),
          if (activeInteraction != null &&
              !dialogueVisible &&
              !inventoryOpen &&
              !shopOpen &&
              !puzzleOpen &&
              !_settingsOpen &&
              !_debugQaOpen)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 24, bottom: 20),
                  child: FilledButton.icon(
                    key: const Key('interact-button'),
                    onPressed: () => _activateInteraction(activeInteraction),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(activeInteraction.promptLabel),
                  ),
                ),
              ),
            ),
          if (inventoryOpen &&
              !dialogueVisible &&
              !shopOpen &&
              !puzzleOpen &&
              !_settingsOpen)
            InventoryOverlay(
              state: inventory,
              onSelect: _inventoryController.select,
              onUse: _inventoryController.consumeSelected,
              onClose: _inventoryController.close,
              onSave: () => ref.read(saveControllerProvider.notifier).saveNow(),
              saveStatus: saveStatus,
            ),
          if (shopOpen &&
              !dialogueVisible &&
              !inventoryOpen &&
              !puzzleOpen &&
              !_settingsOpen)
            ShopOverlay(
              state: shop,
              coins: inventory.coins,
              stock: stock,
              stacks: inventory.stacks,
              onView: ref.read(shopControllerProvider.notifier).show,
              onBuy: ref.read(shopControllerProvider.notifier).buy,
              onSell: ref.read(shopControllerProvider.notifier).sell,
              onTalk: ref.read(shopControllerProvider.notifier).talk,
              onAdvanceTalk: ref
                  .read(shopControllerProvider.notifier)
                  .advanceTalk,
              onClose: _closeShop,
            ),
          if (_settingsOpen &&
              !dialogueVisible &&
              !inventoryOpen &&
              !puzzleOpen)
            SettingsOverlay(onClose: _closeSettings),
          if (puzzleOpen &&
              !dialogueVisible &&
              !inventoryOpen &&
              !shopOpen &&
              !_settingsOpen)
            PuzzleOverlay(
              state: puzzle,
              onSubmit: _puzzleController.submit,
              onReset: _puzzleController.resetInputs,
              onClose: _closePuzzle,
            ),
          if (kDebugMode && _debugQaOpen)
            DebugQaOverlay(
              invincible: invincible,
              message: _debugQaMessage,
              onToggleInvincible: (enabled) => ref
                  .read(debugInvincibilityProvider.notifier)
                  .setEnabled(enabled),
              onRun: _runDebugCommand,
              onWarp: _debugWarp,
              onClose: () => setState(() => _debugQaOpen = false),
            ),
          if (dialogueVisible)
            DialogueOverlay(
              state: dialogue,
              onAdvance: _advanceDialogue,
              onClose: () =>
                  ref.read(dialogueControllerProvider.notifier).close(),
            ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => context.go(AppRoutes.home),
      icon: const Icon(Icons.arrow_back),
    );
  }
}

class _WorldLoadingView extends StatelessWidget {
  const _WorldLoadingView();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'LOADING WORLD',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.mist),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorldErrorView extends StatelessWidget {
  const _WorldErrorView({this.detail});

  /// Non-sensitive diagnostic text from the content failure, when available.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.warning_amber_rounded,
                size: 32,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                'WORLD CONTENT FAILED TO LOAD',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              if (detail != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('RETURN HOME'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EngineStatusIndicator extends StatelessWidget {
  const _EngineStatusIndicator({required this.lifecycle});

  final _EngineLifecycle lifecycle;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (label, color) = switch (lifecycle) {
      _EngineLifecycle.starting => ('STARTING ENGINE', AppColors.mist),
      _EngineLifecycle.ready => ('ENGINE READY', AppColors.ember),
      _EngineLifecycle.failed => ('ENGINE FAILED', colorScheme.error),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.deepSlate.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _EngineErrorView extends StatelessWidget {
  const _EngineErrorView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ColoredBox(
      color: AppColors.voidBlack,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.warning_amber_rounded,
              size: 32,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              'ENGINE FAILED TO START',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.go(AppRoutes.home),
              child: const Text('RETURN HOME'),
            ),
          ],
        ),
      ),
    );
  }
}
