# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation planned as a non-essential capability.

> **Status: Phase 6B — Quests & Pathmere NPCs.** The repository ships a
> playable Pathmere overworld: an authored map with bounds and solid collision,
> animated protagonist and companion, declarative Aster and Nia NPCs, walk-up
> interaction triggers with JSON-backed dialogue, a multi-step Chapter 1 quest,
> an overworld HUD and an inventory shell, plus offline-first local save
> persistence through Drift/SQLite. A single save slot stores the region, player
> position, item quantities and quest progress (`saveSchemaVersion = 2`), with
> **SAVE** in the inventory and **CONTINUE** / **ENTER PATHMERE** on the home
> screen. Combat, puzzles, item catalog content, audio and cloud synchronisation
> are still unimplemented.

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
| Data-driven content | JSON world, character, dialogue and quest content (schema v1 codecs) |
| Tests | `flutter_test` (widget + unit) |

Pure-Dart domain contracts cover exploration, dialogue and quest progression;
Riverpod controllers own application state, and Flame components consume
declarative world/NPC data. Dialogue completion records quest steps, and the HUD
reads the active objective from `QuestController`.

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

**Phase 6B — Quests & Pathmere NPCs.** Implemented:

- a landscape Flutter shell hosting a Flame `EchoesGame` through `GameScreen`,
  with Riverpod application state and GoRouter navigation;
- the authored Pathmere `Village_1` map, loaded from JSON (`WorldDefinition`),
  rendered as a centered background sprite with world bounds, solid collision,
  spawn validation and a zoom-clamped following camera;
- the protagonist's directional idle and walk animations, plus Turin's trailing
  companion follow with its own animation state;
- declarative Aster and Nia placements in Pathmere, loaded from JSON with
  directional idle animations, stable display heights and static feet collision
  footprints;
- `aster_intro` and `nia_intro` JSON dialogues, opened by walk-up `Talk` zones;
- pure-Dart quest and objective progression: `pathmere_chapter_1` advances
  through `Explore the village` -> `Speak with Aster` -> `Speak with Nia` as
  linked dialogues complete, and the overworld HUD shows the active objective;
- a bidirectional engine/UI boundary: `GameEventBus` for engine events and
  `GameCommandBus` plus `MovementGate` for UI commands such as pausing player
  movement;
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

- combat and the dodge-box/joystick system, including health and item-effect
  resolution;
- puzzles;
- item catalog content (the restored catalog is empty, so no item stacks can be
  recreated yet);
- additional save slots, save-slot selection UI and cloud synchronisation;
- audio.

See the architecture documents for the boundaries future phases must respect.
