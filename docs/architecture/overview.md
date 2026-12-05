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

This document describes the architecture as implemented through Phase 4B.1
(overworld HUD and inventory shell). Sections that are still planned say so
explicitly.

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
│   and text sources, image decoding (Drift/SQLite planned)    │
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

**Data (`lib/data`)** implements content access and serialization:
repository implementations under `repositories/`
(`AssetWorldDefinitionRepository`, `AssetCharacterAnimationRepository`,
`AssetCharacterImageRepository`, `AssetDialogueRepository`); schema-v1 codecs
and JSON reading helpers under `serialization/`; `AssetByteSource` and
`ImageDecoder` under `services/`. Drift tables and DAOs (`database/`) and
persistence DTOs (`models/`) are reserved for the save layer. It maps
infrastructure errors into `AppFailure` types from `lib/core/errors/`.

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
`_WorldGameViewState` subscribes with `eventBus.events.listen(_onGameEvent)` and
folds each event into widget state.

New events (quest updated, combat started) are added as further `GameEvent`
subtypes. They must carry plain data or domain entities, never Flame component
references.

### UI → engine

UI-originated intent travels the other way through `lib/core/commands/`:

| Type | Responsibility |
| --- | --- |
| `GameCommand` | Sealed command contract. `SetPlayerMovementEnabled` is the only command today. |
| `GameCommandBus` | Broadcast channel; `EchoesGame` subscribes and applies commands. |
| `MovementGate` | Coordinates pauses from independent owners and sends a command only on the 0 -> 1 and 1 -> 0 transitions. |

Screens never call `find`, mutate component fields or reach into the Flame
component tree. They go through controllers (`DialogueController`,
`InventoryController`) that own UI-facing state and translate intent into
commands. `movementGateProvider` holds the shared gate, so closing a dialogue
cannot resume movement that an open inventory still holds.

### Hosting

`GameWidget` is hosted by `GameScreen`. Flutter widgets are layered above the
game as overlays in `lib/ui/overlays/`: `OverworldHudOverlay` (region/objective
pill and inventory button), `DialogueOverlay` and `InventoryOverlay`. Overlays
read application state and report intent; they do not own simulation state.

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

## Offline-first persistence (planned)

Offline play is the primary experience; cloud sync is optional.

1. Local SQLite (Drift) is the source of truth for save data, inventory, quest
   state and world flags.
2. Bundled JSON under `assets/game_data/` provides read-only authored content
   (characters, items, dialogues, quests, puzzles). Loaders validate and map it
   into domain entities; malformed content becomes `ContentFailure`.
3. Repositories read local storage first. A future synchronisation service
   runs in `lib/services/synchronization/`, using change tracking/outbox
   records and connectivity checks from `lib/services/connectivity/`.
4. Sync failures never block gameplay. The sync layer is optional and must be
   able to run after long offline periods.
5. `AppConstants.saveSchemaVersion` marks the starting point for Drift
   migrations and save-file versioning.

No persistence or synchronisation code exists yet: the bag starts empty in
memory and nothing is saved between sessions. The Drift/SQLite dependency is
intentionally deferred until the save model is approved.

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
map image and both character resource sets through `lib/app/loaders/`, then
constructs `EchoesGame` with the shared `GameEventBus` and `GameCommandBus`. All
dependencies flow inward from this composition root.

## Resolved foundation versions

- Flutter 3.38.5 (stable), Dart 3.10.4
- flame 1.35.1
- flutter_riverpod 3.3.2
- go_router 17.5.0
