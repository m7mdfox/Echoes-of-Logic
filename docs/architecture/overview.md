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

This document describes the intended structure. Only the Phase 1 shell exists
in code; later sections state explicitly what is planned.

## Layers

```
┌──────────────────────────────────────────────────────────────┐
│ Presentation                                                 │
│   lib/app, lib/ui, features/*/presentation                   │
│   Flutter widgets, screens, overlays, Riverpod state          │
├──────────────────────────────────────────────────────────────┤
│ Game engine                                                  │
│   lib/game                                                   │
│   Flame game, world, camera, input, collision, effects       │
├──────────────────────────────────────────────────────────────┤
│ Domain                                                       │
│   features/*/domain                                          │
│   Pure Dart entities, value objects, rules, repository        │
│   contracts, use cases                                       │
├──────────────────────────────────────────────────────────────┤
│ Data                                                         │
│   lib/data                                                   │
│   Drift database, DTOs, datasources, repository implementations│
├──────────────────────────────────────────────────────────────┤
│ Platform services                                            │
│   lib/services                                               │
│   Audio, save, assets, connectivity, synchronisation         │
├──────────────────────────────────────────────────────────────┤
│ Core                                                         │
│   lib/core                                                   │
│   Constants, failures, events, extensions, utilities         │
└──────────────────────────────────────────────────────────────┘
```

### Responsibilities

**Presentation (`lib/app`, `lib/ui`, `features/*/presentation`)** owns Flutter
widgets, layout, accessibility, routing and application state. It renders
`AsyncValue`s, collects input and issues explicit commands. It does not contain
game rules, database access or direct manipulation of Flame components.

**Game engine (`lib/game`)** owns everything that must run inside the Flame
update loop: the `FlameGame`, world composition, camera behaviour, input
adapters, collision detection and visual effects. It is a technical layer, not
a home for game rules. It depends on domain contracts, never on Flutter
widgets, repositories or a database.

**Domain (`features/*/domain`)** is pure Dart. It defines entities, value
objects, invariants, combat/quest/dialogue rules and repository interfaces. It
has no Flutter, Flame, Drift or HTTP imports. Domain code is the most heavily
unit-tested layer.

**Data (`lib/data`)** implements persistence and serialization: Drift tables
and DAOs under `database/`, DTOs under `models/`, JSON/file loaders under
`datasources/`, repository implementations under `repositories/`, and
encode/decode helpers under `serialization/`. It maps infrastructure errors
into `AppFailure` types from `lib/core/errors/`.

**Platform services (`lib/services`)** wrap device capabilities with narrow
interfaces: audio playback, save coordination, asset catalogues, connectivity
probing and future cloud synchronisation. Services are injected through
Riverpod, never called as global singletons.

**Core (`lib/core`)** contains dependency-free building blocks: constants,
route paths, typed failures, the game event contract and small utilities.
Nothing in `core` may import `features`, `data` or `ui`.

## Flutter UI ↔ Flame communication

The boundary is deliberate and bidirectional only through explicit contracts.

### Engine → UI

The engine publishes immutable events to `GameEventBus`
(`lib/core/events/`). In Phase 1 the bus carries `GameReady` when
`EchoesGame.onLoad` completes. `GameScreen` subscribes with a `StreamBuilder`
and the bus is provided by `gameEventBusProvider`.

Future events (dialogue opened, quest updated, combat started) are added as
new `GameEvent` subtypes. They must carry plain data or domain entities, never
Flame component references.

### UI → engine

UI-originated intent (pause, interact, open inventory) will go through an
application-level command/controller object created by `lib/app/providers/`.
Screens call commands; commands validate and forward to the game session.
Screens must not call `find`, mutate component fields or reach into the Flame
component tree.

Phase 1 establishes only the engine-to-UI direction. The command channel is
introduced when the first interaction exists, so no speculative abstraction is
shipped now.

### Hosting

`GameWidget` is hosted by `GameScreen`. Flutter widgets can be layered above
the game as overlays (`lib/ui/overlays/`), which is the intended place for HUD,
dialogue boxes and menus. Overlays read application state; they do not own
simulation state.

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
  (for example `features/inventory/domain/inventory_repository.dart`).
- Implementations live in `lib/data/repositories/` and depend on datasources.
- Riverpod providers in `lib/app/providers/` or feature presentation code bind
  the interface to an implementation.
- Callers depend on the interface, so tests substitute fakes and the future
  cloud sync layer can swap data sources without touching features.
- Repositories return domain entities or typed `AppFailure`s; raw JSON and
  Drift rows never cross into presentation.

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

None of the persistence or synchronisation code exists in Phase 1. The
drift/database dependency is intentionally deferred until the save model is
approved.

## Dependency rules summary

| From | May depend on |
| --- | --- |
| `core` | Dart SDK and Flutter foundation only |
| `features/*/domain` | `core` |
| `data` | domain contracts, `core`, storage/network packages |
| `game` | domain contracts, `core`, Flame |
| `ui`, `app` | features, domain, `core`, Flutter, Riverpod, GoRouter |
| `services` | `core`, platform packages |

Forbidden: `domain → game`, `domain → ui`, `game → data`, `ui → game
components`, `core → any feature`.

## Runtime composition

`main.dart` initialises Flutter, locks landscape orientation and installs a
`ProviderScope`. `EchoesOfLogicApp` reads `appRouterProvider` and configures
`MaterialApp.router`. `GameScreen` creates the `EchoesGame` with the injected
`GameEventBus`. All dependencies flow inward from this composition root.

## Resolved foundation versions

- Flutter 3.38.5 (stable), Dart 3.10.4
- flame 1.35.1
- flutter_riverpod 3.3.2
- go_router 17.5.0
