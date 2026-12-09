# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation available as a non-essential capability.

> **Status: Phase 15 — Full Chapter 1 Loop, Status Effects, Shop & SRS ASRs.**
> The repository ships a playable Pathmere overworld spread across two connected
> regions (`pathmere_village_1` ↔ `pathmere_village_2`) with enterable building
> interiors, an animated protagonist and companions, declarative Aster and Nia
> NPCs, walk-up interaction triggers with JSON-backed dialogue, and a four-step
> Chapter 1 quest. The Chapter 1 finale plays the `axiom_warden_intro` dialogue
> before the multi-pose **Axiom Warden** battle; victory or a spare completes the
> `defeat_axiom_warden` objective. Chapter 1 key items (the **Holographic Map
> Device** and **Nia's Handmade Map**) are awarded idempotently, and collectible
> overworld pickups persist their ids.
>
> Phases 13–15 add extensible status effects, JSON enemy/ability/item catalogs,
> overworld pickups, an inventory and battle consumables, the **Pathmere Trader**
> shop, a 0.5-second attack telegraph, a first-battle Mercy tutorial, a Settings
> overlay, a `slot_1_previous` local backup fallback, and a `kDebugMode` QA
> overlay. Local saves use schema `saveSchemaVersion = 5` and persist coins,
> defeated placements and collected pickups through Drift and S3 envelopes. The
> live AWS S3 archive is verified in `eu-north-1`; the Android emulator reaches
> the local backend through `10.0.2.2:8080`.

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Local persistence | Drift + SQLite — single `primary` save slot, schema v5 with `quests_json`, `defeated_enemies_json`, `coins`, `collected_pickups_json` and `offline_sync_queue`, plus a `slot_1_previous` fallback |
| Cloud synchronisation | Offline-first optional sync: `SaveEnvelopeCodec` (XOR/base64 + SHA-256), queued flush/restore with previous-backup fallback, live AWS S3 archive in `echoes-of-logic-bucket` (`eu-north-1`), PEGI-7 moderated community tips |
| Data-driven content | JSON world, character, dialogue, quest, enemy, ability and item content (schema v1 codecs) |
| Combat | Pure-Dart turn engine with multi-pose boss art plus a Flame dodge-box arena |
| Tests | `flutter_test` — 734 tests; `backend` — 17 tests; 295 formatted Dart files |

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

The Android emulator reaches a backend on the host machine through
`http://10.0.2.2:8080`. Other targets default to `http://localhost:8080`.
Override the URL with `--dart-define=BACKEND_BASE_URL=<url>`.

## Analyze and test

```bash
flutter analyze
flutter test
flutter test --coverage
```

The backend suite runs from `backend/`:

```bash
cd backend
dart test
```

There is no integration test suite yet; `integration_test/` is reserved for
device-level flows.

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

**Phase 15 — Full Chapter 1 Loop, Status Effects, Shop & SRS ASRs.** Implemented:

- the **Axiom Warden** boss at `village_2_far_left_boss`, its
  `axiom_warden_intro` dialogue, and the `defeat_axiom_warden` objective;
- extensible `IStatusEffect` combat effects and JSON enemy/ability catalogs;
- JSON item definitions (`logic_tonic`, `stamina_cell`, the Holographic Map
  Device and Nia's Handmade Map) with a synchronous fallback catalog;
- overworld pickups whose collected ids persist, Chapter 1 key-item awards, the
  Pathmere Trader NPC, and a shop that never allows negative coins;
- an inventory overlay with coins, quantities, descriptions and key items, plus
  HP and Stamina consumables in the battle `ITEM` menu;
- a 0.5-second `INCOMING ATTACK!` telegraph before dodge projectiles, and a
  dismissible first-battle ACT/MERCY tutorial;
- a Settings overlay for four dialogue font scales and remappable Interact,
  Inventory and Pause keys, reachable from Home and the overworld HUD;
- local previous-save fallback under `slot_1_previous` when the primary save
  fails integrity decoding;
- a `kDebugMode` QA overlay with `/give`, `/encounter`, invincibility and region
  warp commands;
- an optional, offline-safe **Online Hub** with Freebuff auth, cloud sync,
  PEGI-7 community tips and the live S3 archive in `echoes-of-logic-bucket`
  (`eu-north-1`).

Chapter 1 story work still remaining:

- the Central Navigation Station logic puzzle in `Village_2`.

Other systems not implemented yet:

- additional save slots and save-slot selection UI;
- audio beyond the opening and battle soundtracks.

See the architecture documents for the boundaries future phases must respect.
