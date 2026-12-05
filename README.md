# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation planned as a non-essential capability.

> **Status: Phase 5A — Overworld & Local Save.** The repository ships a
> playable Pathmere overworld: an authored map with bounds and solid collision,
> animated protagonist and companion, walk-up interaction triggers with
> JSON-backed dialogue, an overworld HUD and an inventory shell, plus
> offline-first local save persistence through Drift/SQLite. A single save slot
> stores the region, player position and item quantities, with **SAVE** in the
> inventory and **CONTINUE** / **ENTER PATHMERE** on the home screen. NPCs,
> quests, combat, puzzles, item catalog content, audio and cloud
> synchronisation are still unimplemented.

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Local persistence | Drift + SQLite — single `primary` save slot (`saveSchemaVersion = 1`) |
| Cloud synchronisation | Not yet added (future, optional) |
| Data-driven content | JSON world, character and dialogue content (schema v1 codecs) |
| Tests | `flutter_test` (widget + unit) |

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

**Phase 5A — Overworld & Local Save.** Implemented:

- a landscape Flutter shell hosting a Flame `EchoesGame` through `GameScreen`,
  with Riverpod application state and GoRouter navigation;
- the authored Pathmere `Village_1` map, loaded from JSON (`WorldDefinition`),
  rendered as a centered background sprite with world bounds, solid collision,
  spawn validation and a zoom-clamped following camera;
- the protagonist's directional idle and walk animations, plus Turin's trailing
  companion follow with its own animation state;
- a bidirectional engine/UI boundary: `GameEventBus` for engine events and
  `GameCommandBus` plus `MovementGate` for UI commands such as pausing player
  movement;
- walk-up interaction zones that raise an on-screen prompt and open JSON-backed
  dialogue in a landscape overlay;
- an overworld HUD showing the authored region and objective
  (`Pathmere — Explore the village`) and an inventory overlay that starts empty,
  lists collected items, pauses movement while open, and offers **SAVE**;
- offline-first local save persistence through Drift/SQLite: the single
  `primary` slot (`saveSchemaVersion = 1`) stores the region id, player
  position and item quantities, **CONTINUE** resumes from it and **ENTER
  PATHMERE** starts a new game, deleting the stored slot.

Not implemented yet:

- NPCs and story characters (Aster, Nia);
- quests and quest tracking;
- combat and the dodge joystick, including health and item-effect resolution;
- puzzles;
- item catalog content (the restored catalog is empty, so no item stacks can be
  recreated yet);
- additional save slots, save-slot selection UI and cloud synchronisation;
- audio.

See the architecture documents for the boundaries future phases must respect.
