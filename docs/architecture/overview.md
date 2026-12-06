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

This document describes the architecture as implemented through Phase 6B.1b
(multi-step quests, declarative Pathmere NPCs and dialogue-driven objectives).
Sections that are still planned say so explicitly.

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
│   interaction, movement, effects                             │
├──────────────────────────────────────────────────────────────┤
│ Domain                                                       │
│   features/*/domain                                          │
│   Pure Dart entities, value objects, rules, repository        │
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
companion movement and visual effects. It is a technical layer, not a home for
game rules. It depends on domain contracts, never on Flutter widgets,
repositories or a database.

**Domain (`features/*/domain`)** is pure Dart. It defines entities, value
objects, invariants, combat/quest/dialogue rules and repository interfaces. It
has no Flutter, Flame, Drift or HTTP imports. Domain code is the most heavily
unit-tested layer.

**Data (`lib/data`)** implements content access, serialization and local
persistence: repository implementations under `repositories/`
(`AssetWorldDefinitionRepository`, `AssetCharacterAnimationRepository`,
`AssetCharacterImageRepository`, `AssetDialogueRepository`,
`AssetQuestRepository`, `DriftSaveRepository`); schema-v1 content codecs and
JSON reading helpers under `serialization/` (`WorldDefinitionJsonCodec`,
`CharacterAnimationManifestJsonCodec`, `DialogueSequenceJsonCodec`,
`QuestDefinitionJsonCodec`); `AssetByteSource` and `ImageDecoder` under
`services/`; and the hand-written Drift `SaveDatabase` with its single
`save_slots` table under `database/`. Save schema version 2 adds `quests_json`
and an `onUpgrade` migration from v1. Persistence DTOs (`models/`) and
`datasources/` stay reserved, because a save row maps directly to the domain
`GameSaveSnapshot`. It maps infrastructure errors into `AppFailure` types from
`lib/core/errors/`.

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
changes carrying only the trigger id, dialogue id and prompt label.
`PlayerPositionChanged` reports the player's world position once on load, at most
every 0.25 s while moving at least one world unit, and immediately when
movement pauses; the screen mirrors it into `playerPositionProvider` so a save
takes the same position the simulation used. `EchoesGame` also accepts an
optional `initialPlayerPosition`, validates it with the same spawn validator and
falls back to the authored spawn when the restored position is blocked.
`_WorldGameViewState` subscribes with `eventBus.events.listen(_onGameEvent)` and
folds each event into widget state.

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

### UI → engine

UI-originated intent travels the other way through `lib/core/commands/`:

| Type | Responsibility |
| --- | --- |
| `GameCommand` | Sealed command contract. `SetPlayerMovementEnabled` is the only command today. |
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
pill and inventory button), `DialogueOverlay` and `InventoryOverlay`. The HUD
receives `OverworldHudOverlay.activeObjectiveLabel` from `QuestController`, which
takes precedence over the authored world objective while a quest is active.
Overlays read application state and report intent; they do not own simulation
state.

## Feature modules

| Feature | Layers | Responsibility |
| --- | --- | --- |
| `exploration` | `domain` | World definition, bounds, solids, interaction zones, NPC placements, spawn validation |
| `characters` | `domain` | Animation manifests, atlases, requirements, facings, portraits |
| `dialogue` | `domain`, `application` | Dialogue sequences, repository contract, `DialogueController` |
| `quests` | `domain`, `application` | `QuestDefinition`, steps, progress, repository contract, `QuestController` |
| `inventory` | `domain`, `application` | Items, stacks, effects, `ItemCatalog`, `InventoryController` |
| `save` | `domain`, `application` | `GameSaveSnapshot`, `SaveItemEntry`, `SaveQuestEntry`, `SaveRepository`, `SaveController` |

Each feature exposes only its domain contracts and presentation providers.
`dialogue` references quest ids as plain strings and advances them through the
application controller, so the dialogue domain does not import `quests`. `save`
depends on the `exploration`, `inventory` and quest progress domain values, not
the reverse, so the engine never knows how a save is stored.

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

Loaders cache nothing and hand ownership to the caller: `GameScreen` transfers
character resources to `EchoesGame` and disposes anything it still owns on a
failure path. `characterAnimationResourcesLoaderProvider` and
`mapImageLoaderProvider` expose them to the screen.

## Local save persistence and sync

Offline play is the primary experience; cloud sync is optional. The primary
save slot ships today.

**Shipped (Phases 5A.1, 6A.1 and 6B.1b)**

- `SaveDatabase` (`lib/data/database/save_database.dart`) is a hand-written
  Drift database with one table, `save_slots`: `slot_id` (primary key),
  `region_id`, `player_x`, `player_y`, `items_json`, `quests_json`,
  `schema_version` and `updated_at_utc`. Production opens it lazily over
  `getApplicationDocumentsDirectory()`; tests inject
  `NativeDatabase.memory()`. No code generation, DAOs or DTOs exist.
- `DriftSaveRepository` implements the domain `SaveRepository` with
  parameterised SQL and maps SQLite errors, corrupt item/quest JSON and a schema
  mismatch to `StorageFailure` (`save_read_failed`, `save_write_failed`,
  `save_version_mismatch`, `save_corrupt`).
- `GameSaveSnapshot`, `SaveItemEntry` and `SaveQuestEntry` are pure domain values
  validated on construction. `AppConstants.primarySaveSlot` names the single
  slot and `AppConstants.saveSchemaVersion = 2` is written into every row and
  compared on load. `SaveDatabase.onUpgrade` adds `quests_json` to v1 databases
  and rewrites their rows with empty quest progress, preserving region,
  position and inventory.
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
  coordinates as `EchoesGame.initialPlayerPosition`. `ItemCatalog` is empty
  until item content is authored, so ids it cannot resolve are dropped instead
  of failing the load.

**Planned (not implemented)**

1. Multi-slot selection UI and slots beyond `primary`.
2. World flags and puzzle progress persistence.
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
`MaterialApp.router`. `GameScreen` watches `worldDefinitionProvider`, loads the
map image, protagonist/Turin resources and each unique NPC character through
`lib/app/loaders/`, applies a pending save restore, then constructs `EchoesGame`
with the shared `GameEventBus`, `GameCommandBus` and `npcResources`. Quest
content loads through `questRepositoryProvider` and `questDefinitionsProvider`;
`questControllerProvider` seeds progress and supplies the HUD objective. All
dependencies flow inward from this composition root: `saveDatabaseProvider` and
`saveRepositoryProvider` bind the Drift implementation, and a **SAVE** from the
inventory reaches it through `SaveController`.

## Resolved foundation versions

- Flutter 3.38.5 (stable), Dart 3.10.4
- flame 1.35.1
- flutter_riverpod 3.3.2
- go_router 17.5.0
