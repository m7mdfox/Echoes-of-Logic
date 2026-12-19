# Architecture Overview

## Goals

Echoes of Logic must remain maintainable as a large 2D RPG while shipping as a
mobile-first, offline-first experience. The architecture therefore optimises
for:

- clear separation between game simulation and Flutter presentation;
- domain rules that can be tested without Flutter, Flame or a database;
- explicit, narrow communication between the Flutter UI and the Flame engine;
- replaceable infrastructure (storage, audio, future networking);
- feature modules that can grow independently without circular imports.

This document describes the architecture as implemented through Phase 18B
(Axiom Warden boss, status effects, JSON enemy/ability/item catalogs, overworld
pickups, inventory and battle consumables, Pathmere Trader shop, Chapter 1 key
items, attack telegraph, Mercy tutorial, Settings overlay, local save backup,
and debug QA overlay, plus the grid-based circuit puzzle at the Central
Navigation Station, the completed five-step `pathmere_chapter_1` arc ending in
`nias_promise.json`, saved puzzle progress, and the Phase 10 online stack:
Online Hub, Drift sync queue, SHA-256 checksummed save envelopes, PEGI-7
moderation, pure-Dart shelf backend, and AWS VPC blueprint). Sections that are
still planned say so explicitly.

## Layers

```
┌──────────────────────────────────────────────────────────────┐
│ Presentation                                                 │
│   lib/app, lib/ui, features/*/application                    │
│   Flutter widgets, screens, overlays, Riverpod state         │
├──────────────────────────────────────────────────────────────┤
│ Game engine                                                  │
│   lib/game                                                   │
│   Flame game, world, characters, camera, input, collision,   │
│   interaction, movement, scene transitions, combat arena,    │
│   effects                                                    │
├──────────────────────────────────────────────────────────────┤
│ Domain                                                       │
│   features/*/domain                                          │
│   Pure Dart entities, value objects, rules, repository       │
│   contracts, use cases                                       │
├──────────────────────────────────────────────────────────────┤
│ Data                                                         │
│   lib/data                                                   │
│   Repository implementations, schema-v1 codecs, asset byte   │
│   and text sources, image decoding, Drift save database      │
├──────────────────────────────────────────────────────────────┤
│ Platform services                                            │
│   lib/services                                               │
│   Audio, save, assets, connectivity, synchronisation         │
├──────────────────────────────────────────────────────────────┤
│ Core                                                         │
│   lib/core                                                   │
│   Constants, failures, events, commands, extensions, utils   │
└──────────────────────────────────────────────────────────────┘
```

### Responsibilities

**Presentation (`lib/app`, `lib/ui`, `features/*/application`)** owns Flutter
widgets, layout, accessibility, routing and application state. It renders
`AsyncValue`s, collects input and issues explicit commands. It does not contain
game rules, database access or direct manipulation of Flame components.

**Game engine (`lib/game`)** owns everything that must run inside the Flame
update loop: the `FlameGame`, world composition, character rendering, camera
behaviour, input adapters, collision detection, interaction proximity,
companion movement, scene fades and transitions, the dodge-box arena and visual
effects. It is a technical layer, not a home for game rules: the arena renders
and times, while `DodgeSimulation` decides what a hit means. It depends on
domain contracts, never on Flutter widgets, repositories or a database.

**Domain (`features/*/domain`)** is pure Dart. It defines entities, value
objects, invariants, combat/quest/dialogue rules and repository interfaces. It
has no Flutter, Flame, Drift or HTTP imports. Domain code is the most heavily
unit-tested layer.

**Data (`lib/data`)** implements content access, serialization and local
persistence: repository implementations under `repositories/`
(`AssetWorldDefinitionRepository`, `AssetCharacterAnimationRepository`,
`AssetCharacterImageRepository`, `AssetDialogueRepository`,
`AssetQuestRepository`, `AssetEnemyRepository`, `AssetAbilityRepository`,
`AssetItemRepository`, `AssetPuzzleRepository`, `DriftSaveRepository`); content
codecs and JSON reading helpers under `serialization/`
(`WorldDefinitionJsonCodec`, `CharacterAnimationManifestJsonCodec`,
`DialogueSequenceJsonCodec`, `QuestDefinitionJsonCodec`,
`EnemyDefinitionJsonCodec`, `CombatAbilityJsonCodec`, `ItemJsonCodec` and
`PuzzleDefinitionJsonCodec`, schema v2 for circuit puzzles); `AssetByteSource`
and `ImageDecoder` under `services/`; and the hand-written Drift `SaveDatabase`
with its single `save_slots` table under `database/`. Save schema version 6
adds `quests_json`, `defeated_enemies_json`, `coins`, `collected_pickups_json`,
`party_json` and `solved_puzzles_json`, plus the `offline_sync_queue` table,
through ordered `onUpgrade` migrations from v1.
`DriftSaveRepository` writes the prior valid row to `slot_1_previous` before a
replacement and falls back to it when the primary row fails integrity decoding.
Persistence DTOs (`models/`) and `datasources/` stay reserved, because a save row
maps directly to the domain `GameSaveSnapshot`. It maps infrastructure errors
into `AppFailure` types from `lib/core/errors/`.

**Platform services (`lib/services`)** wrap device capabilities with narrow
interfaces: audio playback, save coordination, asset catalogues, connectivity
probing and future cloud synchronisation. Services are injected through
Riverpod, never called as global singletons.

**Core (`lib/core`)** contains dependency-free building blocks: constants,
route paths, typed failures, the event and command contracts, and small
utilities. Nothing in `core` may import `features`, `data` or `ui`.

## Flutter UI ↔ Flame communication

The boundary is deliberate and bidirectional only through explicit contracts.

### Engine → UI

The engine publishes immutable events to `GameEventBus` (`lib/core/events/`),
provided by `gameEventBusProvider`. `EchoesGame` emits `GameReady` when
`onLoad` completes and `GameLoadFailed` on setup failure;
`InteractionAvailable` and `InteractionUnavailable` report walk-up trigger
changes carrying only the trigger id, dialogue id, scene target, item id, puzzle
id (`puzzleId`/`isPuzzle`), and prompt label, so the UI can tell a dialogue
prompt from a door, pickup or puzzle without knowing engine state. `PlayerPositionChanged` reports the player's world position once on load,
at most every 0.25 s while moving at least one world unit, and immediately when
movement pauses; the screen mirrors it into `playerPositionProvider` so a save
takes the same position the simulation used. `EchoesGame` also accepts an
optional `initialPlayerPosition`, validates it with the same spawn validator and
falls back to the authored spawn when the restored position is blocked.
`RegionChanged` carries the live world id after a successful load and after every
scene swap, so `SaveController` records the region the player is really in and a
save taken inside the bakery reopens there. `DodgeCompleted` reports a finished
dodge run as plain numbers (hits taken, duration) for `CombatController` to
apply. `EnemyEncounterTriggered` reports an overworld contact (placement id,
enemy id) so `GameScreen` can start the battle and resolve the enemy from the
popped `CombatPhase`. `_WorldGameViewState` subscribes with
`eventBus.events.listen(_onGameEvent)` and folds each event into widget state.

New events (combat started, and similar simulation notifications) are added as
further `GameEvent` subtypes. They must carry plain data or domain entities,
never Flame component references. Quest progress is application state, not an
engine event: `DialogueController` records the completed step through
`QuestController`, and the HUD reacts to that Riverpod state.

World NPCs are declarative. `WorldDefinition.npcPlacements` holds validated
`WorldNpcPlacement` values, and `EchoesGame` spawns one `NpcComponent` per
placement using a `CharacterAnimationResources` map keyed by `characterId`.
`NpcComponent` renders the directional idle, derives a stable scale from the
canonical `idle/down` frame and owns no resources; `GameScreen` loads each unique
NPC character once and transfers ownership to the game. Collision remains
ordinary `WorldSolidArea` geometry (the NPC feet footprints), not component
state.

World enemies are declarative too. `WorldDefinition.enemyPlacements` holds
validated `WorldEnemyPlacement` values (id, enemy id, world position,
`WorldSize` hitbox, display name), and `EchoesGame` spawns one procedural
`OverworldEnemyComponent` (`lib/game/components/overworld_enemy_component.dart`)
per placement. The codec parses an optional `"enemies"` root array
(`$.enemies[i]`); each entry needs `id`, `enemyId`, `x`/`y` and `width`/
`height`. On first body-overlap, `EchoesGame` emits `EnemyEncounterTriggered`
(placement id, enemy id) and suppresses repeats until the engagement resolves.
`ResolveOverworldEnemy` removes a defeated placement or re-arms an undefeated
one only once the body leaves its footprint, so there is no re-trigger loop and
no teleport. Resolution is no longer session-only: `GameSaveSnapshot`
`defeatedEnemyIds` carries the ids through Drift and cloud envelopes, and
`EchoesGame(initialDefeatedEnemyIds: ...)` seeds the set before enemies spawn.
`encounterForEnemyId` (`lib/features/combat/domain/encounter_registry.dart`)
resolves an enemy id to a fresh `CombatState`, and
`CombatController.startEncounterById` drives it.

### UI → engine

UI-originated intent travels the other way through `lib/core/commands/`:

| Type | Responsibility |
| --- | --- |
| `GameCommand` | Sealed command contract: `SetPlayerMovementEnabled` gates player input, `ActivateInteractionZone` asks the engine to perform a scene zone's world change, and `ResolveOverworldEnemy` tells the engine to remove or re-arm an overworld enemy after a battle. |
| `GameCommandBus` | Broadcast channel; `EchoesGame` subscribes and applies commands. |
| `MovementGate` | Coordinates pauses from independent owners and sends a command only on the 0 -> 1 and 1 -> 0 transitions. |

Screens never call `find`, mutate component fields or reach into the Flame
component tree. They go through controllers (`DialogueController`,
`InventoryController`, `SaveController`) that own UI-facing state and translate
intent into commands or repository calls. Saving is a `SaveRepository` write
issued by `SaveController`, never a Flame component or widget touching Drift. `movementGateProvider` holds the shared gate, so closing a dialogue
cannot resume movement that an open inventory still holds.

### Hosting

`GameWidget` is hosted by `GameScreen`. Flutter widgets are layered above the
game as overlays in `lib/ui/overlays/`: `OverworldHudOverlay` (region/objective
pill, inventory and settings buttons), `DialogueOverlay`, `InventoryOverlay`,
`TraderShopOverlay`, `PuzzleOverlay` (with `CircuitBoard` and
`CircuitPieceIcon` for the circuit puzzle), `SettingsOverlay` and the
`kDebugMode`-only `DebugQaOverlay`. The HUD receives `OverworldHudOverlay.activeObjectiveLabel`
from `QuestController`, which takes precedence over the authored world objective
while a quest is active. `BattleScreen` composes `AttackTelegraph` before the
dodge arena and `MercyTutorialCard` on the first encounter. Overlays read
application state and report intent; they do not own simulation state.
`SettingsController` owns the dialogue font scale and keyboard bindings.
`GameScreen` maps those bindings to Interact, Inventory and Pause, and
`DialogueOverlay` applies the selected scale directly to its text styles.

## Feature modules

| Feature | Layers | Responsibility |
| --- | --- | --- |
| `exploration` | `domain` | World definition, bounds, solids, interaction zones, NPC placements, enemy placements (`WorldEnemyPlacement`, `WorldSize`), spawn validation |
| `characters` | `domain` | Animation manifests, atlases, requirements, facings, portraits |
| `dialogue` | `domain`, `application` | Dialogue sequences, repository contract, `DialogueController` |
| `quests` | `domain`, `application` | `QuestDefinition`, steps, progress, repository contract, `QuestController` |
| `inventory` | `domain`, `application` | Items, `ItemDefinition`, stacks, HP/Stamina effects, `ItemCatalog`, `InventoryController` with coins and purchases |
| `combat` | `domain`, `application` | `IStatusEffect`, `CombatEngine`, `DodgeSimulation`, combat stats/state/actions, JSON enemy/ability catalogs, `encounterForEnemyId` registry, `CombatController` |
| `puzzles` | `domain`, `application` | Grid circuit routing (`Direction`, `CircuitPieceType`, `PlacedPiece`, `CircuitCell`, `CircuitEvaluation`, `CircuitEvaluator`, `PuzzleDefinition`), `PuzzleRepository`, `PuzzleController` |
| `settings` | `application` | `SettingsController`: dialogue font scale and Interact/Inventory/Pause key bindings |
| `save` | `domain`, `application` | `GameSaveSnapshot` (coins, pickups, defeated enemies, solved puzzles), `SaveItemEntry`, `SaveQuestEntry`, `SaveRepository`, `SaveController`, `slot_1_previous` fallback |
| `online` | `domain`, `data`, `application` | Freebuff auth sessions, cloud save sync queue, PEGI-7 content filter, community posts, `OnlineHubScreen` |

Each feature exposes only its domain contracts and presentation providers.
`dialogue` references quest ids as plain strings and advances them through the
application controller, so the dialogue domain does not import `quests`. `save`
depends on the `exploration`, `inventory` and quest progress domain values, not
the reverse, so the engine never knows how a save is stored. `combat` owns its
rules end to end: `CombatController` is the only application entry point, and
`lib/game/combat/` steps a `DodgeSimulation` rather than re-implementing one.

## Scene transitions, doors and the region catalog

World changes have exactly one engine path. `SceneTransition`
(`lib/game/scene/scene_transition.dart`) carries a target world id, an entry
point and an arrival facing, and `EchoesGame._beginSceneTransition` is the only
way to start one:

| Source | Builds the transition from |
| --- | --- |
| `SceneEdgeLink` (walking off a horizontal boundary) | the link's `toWorldId`/`entryPoint`, facing derived from the exit edge |
| `ActivateInteractionZone` (a door or exit mat) | the zone's `targetRegionId`/`targetEntryPoint`/`facing` |

Both then share the `SceneFade` out/in, the black-frame `LoadedScene` swap, the
`PlayerSpawnValidator` check on the arrival body (a blocked entrance cancels and
fades back in), NPC respawn, interaction-tracker rebuild and the `RegionChanged`
emission.

Interaction zones are a union: `WorldInteractionZone` keeps its dialogue form
and adds `.scene(...)`, `.pickup(...)` and `.puzzle(...)` targets, the last
carrying a `puzzleId` that `GameScreen` opens through `PuzzleController`. The
world codec accepts `dialogueId`, `targetRegionId` + `targetEntryPoint` +
`targetFacing`, `itemId` or `puzzleId`, rejects invalid or missing targets, and
needs no schema bump because every field is optional. Zones stay pure Dart and
remain non-colliding geometry.

`pathmereRegionAssetPaths` (`lib/data/repositories/`
`asset_world_definition_repository.dart`) is the single region catalog. It
resolves both overworld regions and the three interiors, and it is reused by
fresh starts, `worldDefinitionProvider`, region-aware **CONTINUE** and
`AssetSceneLoader`, so a transition and a restored save can never disagree about
which asset a region id means.

## Keeping domain logic engine-independent

- Domain entities are plain Dart classes with no annotations from Flame or
  Flutter.
- Flame components translate simulation state into rendering. When a rule is
  needed (for example, whether a dodge is legal), the component asks an
  injected domain service; it does not embed the rule in `update()`.
- Dependency direction is always `game → domain` and `presentation → domain`,
  never the reverse.
- Domain tests run with `dart test`-style unit tests and need no game loop.

## Repositories

- A repository contract is declared in the owning feature's domain layer
  (for example `features/exploration/domain/world_definition_repository.dart`
  or `features/dialogue/domain/dialogue_repository.dart`).
- Implementations live in `lib/data/repositories/` and depend on datasources.
- Riverpod providers in `lib/app/providers/` or feature presentation code bind
  the interface to an implementation.
- Callers depend on the interface, so tests substitute fakes and the future
  cloud sync layer can swap data sources without touching features.
- Repositories return domain entities or typed `AppFailure`s; raw JSON and
  Drift rows never cross into presentation.

## Composition layer (`lib/app/loaders/`)

`lib/app/loaders/` is the only place that binds `lib/data/` adapters to
`lib/game/` contracts, because neither layer may import the other:

| Loader | Binds |
| --- | --- |
| `AssetCharacterAnimationResourcesLoader` | `AssetCharacterAnimationRepository`, `AssetCharacterImageRepository`, `RootBundleAssetTextSource`, `RootBundleAssetByteSource`, `FlutterImageDecoder` → `CharacterAnimationResources` |
| `AssetMapImageLoader` | `RootBundleAssetByteSource`, `FlutterImageDecoder` → `ui.Image` for the world map |
| `AssetSceneLoader` | `AssetWorldDefinitionRepository` metadata, `RootBundleAssetTextSource`, `WorldDefinitionJsonCodec`, `AssetMapImageLoader` → `LoadedScene` for a runtime world swap |

Loaders cache nothing and hand ownership to the caller: `GameScreen` transfers
character resources to `EchoesGame` and disposes anything it still owns on a
failure path. `EchoesGame` disposes a `LoadedScene.mapImage` it never mounts.
`characterAnimationResourcesLoaderProvider`, `mapImageLoaderProvider` and
`sceneLoaderProvider` expose them to the screen. `pathmereSceneLinks` also lives
here, because it composes domain `SceneEdgeLink` values with Pathmere ids.

## Local save persistence and sync

Offline play is the primary experience; cloud sync is optional. The primary
save slot ships today.

**Shipped (Phases 5A.1, 6A.1 and 6B.1b)**

- `SaveDatabase` (`lib/data/database/save_database.dart`) is a hand-written
  Drift database with one save table, `save_slots`: `slot_id` (primary key),
  `region_id`, `player_x`, `player_y`, `items_json`,   `quests_json`, `defeated_enemies_json`, `coins`, `collected_pickups_json`,
  `party_json`, `solved_puzzles_json`, `schema_version` and
  `updated_at_utc`. Production
  opens it lazily over
  `getApplicationDocumentsDirectory()`; tests inject
  `NativeDatabase.memory()`. No code generation, DAOs or DTOs exist.
- `DriftSaveRepository` implements the domain `SaveRepository` with
  parameterised SQL and maps SQLite errors, corrupt item/quest JSON and a schema
  mismatch to `StorageFailure` (`save_read_failed`, `save_write_failed`,
  `save_version_mismatch`, `save_corrupt`).
- `GameSaveSnapshot`, `SaveItemEntry` and `SaveQuestEntry` are pure domain values
  validated on construction. `AppConstants.primarySaveSlot` names the single
  slot and `AppConstants.saveSchemaVersion = 6` is written into every row and
  compared on load. `GameSaveSnapshot.defeatedEnemyIds` stores sorted resolved
  overworld placement ids, `coins` stores the current balance,
  `collectedPickupIds` stores collected pickup ids, `partyMemberIds` stores the
  recruited party and `solvedPuzzleIds` stores solved puzzle ids; all default
  for legacy payloads and are copied by `copyWith`. `SaveDatabase.onUpgrade`
  adds `quests_json` to v1 databases, creates the `offline_sync_queue` table,
  adds `defeated_enemies_json` with a `'[]'` default, adds `coins` and
  `collected_pickups_json` at schema 5, and adds `party_json` and
  `solved_puzzles_json` at schema 6. `DriftSaveRepository.save` writes the
  previous valid row to `slot_1_previous` before replacing the primary row, and
  `load` falls back to that row when the primary fails integrity decoding.
- `SaveController` builds a snapshot from the loaded world, the mirrored
  position (`playerPositionProvider`, fed by `PlayerPositionChanged`), the
  inventory stacks and the active quest progress, then writes it when the
  inventory shows **SAVE**. The `hasSaveProvider` probe decides whether
  `HomeScreen` offers **CONTINUE**; **CONTINUE** loads the row into
  `pendingRestoreProvider`, and **ENTER PATHMERE** deletes it and starts a new
  game.
- `GameScreen` consumes the pending restore exactly once: it resolves item ids
  through `ItemCatalog`, replaces the bag with
  `InventoryController.replaceAll`, seeds `QuestController` with restored
  progress that still matches authored quest steps, and passes the saved
  coordinates as `EchoesGame.initialPlayerPosition` and the saved placement ids
  as `initialDefeatedEnemyIds`. `ItemCatalog` is empty until item content is
  authored, so ids it cannot resolve are dropped instead of failing the load.

**Planned (not implemented)**

1. Multi-slot selection UI and slots beyond `primary`.
2. World flags beyond the saved puzzle ids.
3. A synchronisation service in `lib/services/synchronization/` with change
   tracking/outbox records and connectivity checks from
   `lib/services/connectivity/`. Sync failures must never block gameplay, and
   the layer must tolerate long offline periods.
4. `lib/services/save/` stays reserved for cross-feature save orchestration.

## Dependency rules summary

| From | May depend on |
| --- | --- |
| `core` | Dart SDK and Flutter foundation only |
| `features/*/domain` | `core` |
| `data` | domain contracts, `core`, storage/network packages |
| `game` | domain contracts, `core`, Flame |
| `ui` | features, domain, `core`, Flutter, Riverpod, GoRouter |
| `app` | everything above; composition root and `lib/app/loaders/` may bind `data` to `game` |
| `services` | `core`, platform packages |

Forbidden: `domain → game`, `domain → ui`, `game → data`, `ui → game
components`, `core → any feature`.

## Runtime composition

`main.dart` initialises Flutter, locks landscape orientation and installs a
`ProviderScope`. `EchoesOfLogicApp` reads `appRouterProvider` and configures
`MaterialApp.router`. `GameScreen` watches
`worldDefinitionProvider(initialRegionIdProvider)`, loads the map image,
protagonist/Turin resources and each unique NPC character through
`lib/app/loaders/`, applies a pending save restore, then constructs `EchoesGame`
with the shared `GameEventBus`, `GameCommandBus`, `sceneLoaderProvider` and
`npcResources`. Quest content loads through `questRepositoryProvider` and
`questDefinitionsProvider`; `questControllerProvider` seeds progress and supplies
the HUD objective. `currentRegionIdProvider` mirrors `RegionChanged` for saves,
and `BattleScreen` reads `combatControllerProvider` while pausing the overworld.
All dependencies flow inward from this composition root: `saveDatabaseProvider`
and `saveRepositoryProvider` bind the Drift implementation, and a **SAVE** from
the inventory reaches it through `SaveController`.

## Combat

Combat is split so the rules are testable without Flame and the Flame side only
renders and times.

- **Domain (`lib/features/combat/domain/`)** — `CombatantStats`,
  `CombatPhase`, sealed `CombatAction`, `CombatSkillDefinition`,
  `CombatActDefinition`, `AttackPatternDefinition`, `EnemyDefinition`,
  `CombatState`, the deterministic `CombatEngine`, `DodgeSimulation` and the
  `debugCorruptedNodeEncounter` fixture. An enemy opts into ACT by declaring
  `CombatActDefinition` entries; each choice adds Spare progress and a battle-log
  line. The engine resolves FIGHT, stamina-costing SKILL, ITEM healing and
  MERCY, selects an authored attack pattern per turn and terminates on a defeated
  enemy, a full Spare bar or a defeated player. Actions outside `playerTurn`
  throw, so an out-of-order UI cannot corrupt a turn. `DodgeSimulation` is a
  standalone model: normalized movement, strict box clamping, authored
  projectile spawns, circle collisions with i-frames and a finite duration.
- **Application (`lib/features/combat/application/combat_controller.dart`)** —
  `CombatController` (`combatControllerProvider`) starts encounters, routes
  player actions, consumes HP and Stamina items through `InventoryController`,
  completes dodge runs, enforces the debug invincibility rule and clears the
  battle.
- **Engine (`lib/game/combat/`)** — `DodgeArenaGame` owns frame timing and
  rendering, steps the shared simulation from `VirtualJoystick`, syncs
  `SoulComponent`/`ProjectileComponent`/`DodgeBoxComponent` and emits one
  `DodgeCompleted` through a battle-scoped `GameEventBus`.
- **Presentation** — `BattleScreen` (`AppRoutes.battle`) pauses the overworld
  through `MovementGate` while mounted, hosts the arena during `enemyDodge` and
  applies results; `BattleHud` renders HP/Stamina/Spare bars, the four action
  buttons, the ACT/SKILL/ITEM menus and the terminal banners. `AttackTelegraph`
  holds the dodge arena for a deterministic 500 ms before projectiles spawn, and
  `MercyTutorialCard` explains ACT/MERCY on the first battle. `GameScreen` adds
  `kDebugMode`-only **TEST BATTLE** and **QA DEBUG** controls, and overworld
  contact with a `WorldEnemyPlacement` opens the same `/battle` route;
  `BattleScreen._returnToPathmere` pops the terminal `CombatPhase` so
  `GameScreen` can resolve the enemy (victory or spare removes it, anything else
  re-arms it on exit).

## Phase 15 milestone

The Chapter 1 loop is complete and durable. Phases 13–15 added the following:

- **Status effects and JSON combat content** — `IStatusEffect` applies timed
  poison, sleep and defense changes. Enemy and ability definitions load from
  `assets/game_data/enemies/` and `assets/game_data/abilities/` with
  synchronous fixtures as the offline fallback.
- **Items and shop** — `ItemDefinition`/`ItemJsonCodec` load four items from
  `assets/game_data/items/`. Overworld pickups add items and persist their ids.
  The Pathmere Trader sells Logic Tonic and Stamina Cell, and `spendCoins` can
  never make the balance negative. Key items are awarded once per save.
- **Inventory and combat consumables** — the scrollable inventory overlay shows
  coins, quantities, descriptions and key items. The ITEM menu lists usable
  items with restore previews, consumes one unit and advances the turn.
- **Usability and reliability** — the attack telegraph, first-battle Mercy
  tutorial, dialogue font scale, remappable controls, `slot_1_previous`
  fallback and `kDebugMode` QA overlay implement the final SRS ASRs.

The Chapter 1 boss flow remains complete and durable.

- **Encounter** — `pathmere_village_2` places `village_2_far_left_boss` at
  `(-735, 0)`, resolving to `pathmere_boss`. `main.dart` loads `Boss.png` and
  `Boss.json`, and the presentation uses the five 78x75 poses in the `idle`
  (frames 0-3) and `cast` (frame 4) tags. The enemy has 64 HP, two attack
  patterns (`axiom_sweep`, `warden_converge`) and three ACT choices:
  `Analyze Axiom`, `Stabilize Core` and `Reason`, each worth 35 Spare.
- **Pre-boss dialogue** — `GameScreen._startOverworldEncounter` recognizes
  `pathmere_boss`, plays `assets/game_data/dialogues/axiom_warden_intro.json`
  through `DialogueController.openAndWait`, then pushes `AppRoutes.battle` only
  after the final line. Closing early re-arms the enemy without a battle. Other
  enemies still open the battle immediately.
- **Quest completion** — a `victory` or `spared` result records
  `pathmere_chapter_1` / `defeat_axiom_warden` through `QuestController`, so the
  HUD objective clears and the four-step Chapter 1 quest completes.
- **Defeated-enemy persistence** — the same resolved result adds the placement
  id to `defeatedEnemyPlacementIdsProvider` and sends
  `ResolveOverworldEnemy`. `SaveController` writes the sorted ids to
  `GameSaveSnapshot.defeatedEnemyIds`; Drift stores them in
  `defeated_enemies_json`, and `SaveEnvelopeCodec` carries the same
  `defeatedEnemyIds` key into cloud saves. A restore seeds both `EchoesGame` and
  the provider, so the boss and any other defeated placement stay gone.
- **Verified cloud storage** — the live S3 archive is
  `echoes-of-logic-bucket` in `eu-north-1`. A round trip through the local
  backend wrote and read `latest.json` under a user and slot prefix. The Android
  emulator reaches the host backend at `10.0.2.2:8080`. AWS account
  `773005956465` remains subject to an organization SCP that denies
  `s3:CreateBucket`; the existing bucket is usable.

## Phase 16–17B milestone

Chapter 1 is complete and durable. Phases 16A–17B added the following:

- **Circuit puzzle module** — `lib/features/puzzles/domain/` holds pure-Dart
  grid circuit types: `Direction`, `CircuitPieceType`, `PlacedPiece`,
  `CircuitCell`, `CircuitEvaluation`, `CircuitEvaluator` (breadth-first signal
  routing) and `PuzzleDefinition`. Pieces rotate, obstacles block cells, the
  player has limited piece inventory, and evaluation matches the routed signal
  to the target signal. `PuzzleDefinitionJsonCodec` reads schema v2 content and
  `AssetPuzzleRepository` loads `assets/game_data/puzzles/` (now populated with
  `pathmere_navigation_station.json`, a 7x4 grid).
- **Controller and overlay** — `PuzzleController` owns selection, placement,
  rotation, removal, reset, submit and solved ids. `PuzzleOverlay` renders the
  board through `CircuitBoard` and `CircuitPieceIcon`. `GameScreen` opens the
  overlay from a `.puzzle(...)` interaction zone; `pathmere_village_2` places
  the `navigation_station_console` zone on the Central Navigation Station.
- **Quest arc** — `pathmere_chapter_1` now has five steps:
  `read_welcome_sign`, `talk_to_aster`, `talk_to_nia`, `defeat_axiom_warden`
  and `repair_navigation_station`. Solving the console advances the quest, and
  closing the overlay opens `assets/game_data/dialogues/nias_promise.json`
  (`hear_nias_promise`), which completes the chapter.
- **Persistence** — save schema version 6 adds `solved_puzzles_json` (and
  `party_json`) in Drift, `GameSaveSnapshot.solvedPuzzleIds` carries the ids,
  and `SaveEnvelopeCodec` includes `solvedPuzzleIds` for cloud backups. A
  restored save keeps solved consoles solved and does not replay the ending.
- **Phase 17B cleanup** — fixed all 8 remaining analyzer diagnostics (unused
  imports, super parameters, import ordering) and 9 stale or timer-leaking
  tests so the full suite passes with no issues.

## Phase 18A–18B milestone

Phases 18A–18B turn the single circuit puzzle into the 3-stage Central
Navigation Station calibration.

- **Station trigger and live state** — `pathmere_village_2.json` places the
  `navigation_station_console` interaction zone at `(0, -236)`, between Aster
  `(-110, -150)` and Nia `(110, -150)` in the station courtyard. The zone maps to
  puzzle id `pathmere_navigation_station`. `EchoesGame._spawnPuzzleStation()`
  creates one `PuzzleStationComponent`
  (`lib/game/components/puzzle_station_component.dart`) at the zone centre.
  It renders a procedural signal light that pulses amber-red in the corrupted
  state and switches to a slower cyan-green pulse in the repaired state.
  `EchoesGame` accepts `initialSolvedPuzzleIds` so a restored save shows the
  repaired state at once; `MarkPuzzleSolved(navigationStationId)` marks the
  station repaired in the live session. Nothing is stored in the component.
- **Three-stage sequence** — `navigationStationPuzzleIds`
  (`lib/features/puzzles/domain/navigation_station_sequence.dart`) defines the
  order: `pathmere_navigation_station` (`pathmere_navigation_station.json`),
  `pathmere_navigation_relay_2` (`pathmere_navigation_relay_2.json`) and
  `pathmere_navigation_core_3` (`pathmere_navigation_core_3.json`). A walk-up to
  `navigation_station_console` calls `PuzzleController.openNavigationStation()`,
  which opens the first unsolved stage (or the core for inspection when all
  three are solved).
- **Overlay UX** — `PuzzleOverlay` shows stage progress in the header as
  `STAGE n/3` with a checkmark/circle list per circuit. After a valid submit of
  a stage that is not the last, the submit button becomes `NEXT PUZZLE`, which
  opens the next stage through `openNextNavigationPuzzle()`. When all three
  stages are solved, the overlay shows the `STATION REPAIRED` inspection state.
- **Persistence** — `GameScreen._onPuzzleChanged` calls
  `SaveController.flushAutosave()` as each stage passes, so each solved puzzle
  id is written at once to Drift schema v6 `solved_puzzles_json` through
  `GameSaveSnapshot.solvedPuzzleIds`. A restore seeds `PuzzleController` and
  `EchoesGame.initialSolvedPuzzleIds`, so solved stages stay solved and the
  station stays repaired.
- **Quest and ending gate** — the `repair_navigation_station` quest step is
  recorded only when `isNavigationStationRepaired` is true for all three
  solved ids. `nias_promise.json` opens only after all three stages pass and
  the overlay closes; a restored save that already completed the repair does
  not replay the ending.

## Online architecture (Phase 10)

Offline play remains primary; cloud features are optional and never block
gameplay. The client stores queued operations in Drift and flushes them when
connectivity and authentication allow.

### Client (`lib/features/online/`, `lib/core/crypto/`, `lib/core/filters/`)

- `SaveEnvelopeCodec` (`lib/core/crypto/save_envelope.dart`) encodes a
  `GameSaveSnapshot` as XOR/base64 with a SHA-256 checksum; the payload includes
  `defeatedEnemyIds`, `coins` and `collectedPickupIds`. Cloud restore validates
  the checksum and falls back to the previous verified backup on failure.
- `Pegi7ContentFilter` (`lib/core/filters/pegi7_content_filter.dart`) blocks
  profanity and PII (email, phone, URL, street address) before community
  submission.
- `AuthController` manages Freebuff JWT sessions and PEGI-7 parental consent
  for child accounts.
- `CloudSyncController` flushes the Drift v5 `offline_sync_queue`, uploads
  checksummed envelopes, and restores cloud backups into the local save slot.
- `CommunityHubController` loads approved posts by region and submits PEGI-7
  moderated tips, queueing when offline.
- `OnlineHubScreen` (`lib/ui/screens/online_hub_screen.dart`, route
  `AppRoutes.online`) exposes Account, Cloud Sync and Community tabs and is
  reachable from `HomeScreen` without blocking NEW GAME or CONTINUE.
- `DriftOfflineSyncRepository` (`lib/data/repositories/`
  `drift_offline_sync_repository.dart`) persists queued sync operations.

### Backend (`backend/`)

A pure-Dart `shelf` service with role modes `api`, `worker` and `all`, HMAC-
SHA256 JWT auth with parental-consent gating, cloud save versioning with latest
+ previous backup retention, PEGI-7 moderation, and a Docker Compose stack.

### Deployment (`infra/aws/`)

Terraform blueprint for a `10.0.0.0/16` VPC: ALB + WAF, ECS Fargate services,
Multi-AZ RDS PostgreSQL, ElastiCache Redis, versioned S3 and CloudFront. The
live smoke test uses `echoes-of-logic-bucket` in `eu-north-1`
through `S3SaveArchiveStore`, not a local S3 emulator.

## Resolved foundation versions

- Flutter 3.38.5 (stable), Dart 3.10.4
- flame 1.35.1
- flutter_riverpod 3.3.2
- go_router 17.5.0
