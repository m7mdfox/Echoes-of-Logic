# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation planned as a non-essential capability.

> **Status: Phase 8B — Combat, Regions & Interiors.** The repository ships a
> playable Pathmere overworld spread across two connected regions
> (`pathmere_village_1` ↔ `pathmere_village_2`) with three enterable building
> interiors (`pathmere_bakery`, `pathmere_cafe`, `pathmere_sans_shop`), animated
> protagonist and companion, declarative Aster and Nia NPCs, walk-up interaction
> triggers with JSON-backed dialogue, a multi-step Chapter 1 quest, an overworld
> HUD and an inventory shell, offline-first local save persistence through
> Drift/SQLite, and a turn-based combat prototype with a Flame dodge-box arena.
> Door zones offer **Enter** outside a shop and **Exit** on the interior mat; a
> single save slot stores the live region, player position, item quantities and
> quest progress (`saveSchemaVersion = 2`), with **SAVE** in the inventory and
> **CONTINUE** / **ENTER PATHMERE** on the home screen. Enemy and ability JSON
> catalogs, status effects, item catalog content, puzzles, audio and cloud
> synchronisation are still unimplemented. (The Corrupted Node overworld
> encounter in Pathmere Village 2 now launches battle on contact.)

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Local persistence | Drift + SQLite — single `primary` save slot, schema v2 with `quests_json` |
| Cloud synchronisation | Not yet added (future, optional) |
| Data-driven content | JSON world, character, dialogue, quest and interior content (schema v1 codecs) |
| Combat | Pure-Dart turn engine plus a Flame dodge-box arena behind a debug encounter trigger |
| Tests | `flutter_test` — 613 tests across 231 formatted Dart files |

Pure-Dart domain contracts cover exploration, dialogue, quest progression and
combat; Riverpod controllers own application state, and Flame components consume
declarative world/NPC data. Dialogue completion records quest steps, the HUD
reads the active objective from `QuestController`, and `CombatController` drives
`BattleScreen` from `CombatEngine` state. Region changes and door transitions
share one `SceneTransition` path, so the engine validates arrivals, respawns
NPCs and reports `RegionChanged` identically for an edge link and a door zone.

Exact resolved versions are recorded in `pubspec.lock` and summarized in
[`docs/architecture/overview.md`](docs/architecture/overview.md).

## Prerequisites

- Flutter 3.38.5 or newer on the stable channel
- Dart 3.10.4 or newer
- Android SDK for Android builds (Android Studio or command-line tools)
- Xcode on macOS for iOS builds
- Git (recommended for version control)

Verify the environment with:

```bash
flutter doctor -v
flutter --version
```

## Setup

```bash
flutter pub get
```

## Run

```bash
flutter run
```

Select an Android emulator, iOS simulator or physical device. The application
is locked to landscape orientation and supports phones and tablets.

To run on a specific device:

```bash
flutter devices
flutter run -d <device-id>
```

## Analyze and test

```bash
flutter analyze
flutter test
flutter test --coverage
```

There is no integration test suite yet; `integration_test/` is reserved for
device-level flows once gameplay exists.

## Build

```bash
flutter build apk --debug   # Android
flutter build ios --debug   # macOS only
```

## Project documentation

- [Architecture overview](docs/architecture/overview.md)
- [Project structure](docs/architecture/project_structure.md)
- [Development guidelines](docs/development/development_guidelines.md)
- [Design notes](docs/design/) — reserved for art, narrative and systems design

## Current development phase

**Phase 8B — Combat, Regions & Interiors.** Implemented:

- a landscape Flutter shell hosting a Flame `EchoesGame` through `GameScreen`,
  with Riverpod application state and GoRouter navigation;
- two connected Pathmere regions, `pathmere_village_1` and
  `pathmere_village_2` (the Central Navigation Station plaza), joined by authored
  `SceneEdgeLink` exits with a `SceneFade` out/in and a black-frame world swap;
- three enterable shop interiors — `pathmere_bakery` (310x226), `pathmere_cafe`
  (317x237) and `pathmere_sans_shop` (455x236) — authored as ordinary
  `WorldDefinition` JSON with their own perimeter and furniture solids, entered
  by confirming an **Enter** prompt at the shop door and left through an
  **Exit** prompt on the interior mat, which returns to the exact doorway facing
  down;
- the authored Pathmere map loaded from JSON (`WorldDefinition`) and rendered
  with sprite size and position derived from `WorldDefinition.bounds`, so a
  1600x1200 village and a 310x226 room both render correctly, with world bounds,
  solid collision, spawn validation and a zoom-clamped following camera;
- one region catalog (`pathmereRegionAssetPaths`) that resolves overworld
  regions and interiors for fresh starts, door transitions, `SceneLoader` and
  region-aware **CONTINUE**;
- `RegionChanged`, so a save taken inside the bakery reopens inside the bakery;
- the protagonist's directional idle and walk animations, plus Turin's trailing
  companion follow with its own animation state;
- declarative Aster and Nia placements in Pathmere, loaded from JSON with
  directional idle animations, stable display heights and static feet collision
  footprints;
- `aster_intro` and `nia_intro` JSON dialogues, opened by walk-up `Talk` zones in
  `pathmere_village_2`, with the zone tracker and NPCs rebuilt on every region
  swap;
- pure-Dart quest and objective progression: `pathmere_chapter_1` advances
  through `Explore the village` -> `Speak with Aster` -> `Speak with Nia` as
  linked dialogues complete, and the overworld HUD shows the active objective;
- a bidirectional engine/UI boundary: `GameEventBus` for engine events and
  `GameCommandBus` plus `MovementGate` for UI commands such as pausing player
  movement;
- a turn-based combat prototype: a pure-Dart `CombatEngine` resolving **FIGHT**,
  **SKILL**, **ITEMS** and **MERCY** against `EnemyDefinition`/`CombatantStats`,
  `DodgeSimulation` for the bullet-dodging phase, a Flame `DodgeArenaGame` with
  `SoulComponent` and `ProjectileComponent`, and `BattleScreen` / `BattleHud` on
  `AppRoutes.battle`, reachable from a `kDebugMode` **TEST BATTLE** button with
  the in-code `Corrupted Node` debug encounter;
- an inventory overlay that starts empty, lists collected items, pauses
  movement while open, and offers **SAVE**;
- offline-first local save persistence through Drift/SQLite: the single
  `primary` slot (`saveSchemaVersion = 2`) stores the region id, player
  position, item quantities and quest progress through the `quests_json`
  migration; **CONTINUE** resumes from it and **ENTER PATHMERE** starts a new
  game, deleting the stored slot;
- the canonical Chapter 1 story brief archived in
  [`docs/design/chapter_1_story_brief.md`](docs/design/chapter_1_story_brief.md).

Not implemented yet:

- JSON enemy and ability catalogs, status effects, and combat content beyond the
  single in-code debug encounter (no Chapter 1 boss);
- a second overworld enemy beyond the single in-code Corrupted Node placement
  (the **TEST BATTLE** button remains compiled out of release builds);
- puzzles;
- item catalog content (the restored catalog is empty, so no item stacks can be
  recreated yet) and item-effect resolution outside combat healing;
- additional save slots, save-slot selection UI and cloud synchronisation;
- audio beyond the opening soundtrack;

See the architecture documents for the boundaries future phases must respect.
