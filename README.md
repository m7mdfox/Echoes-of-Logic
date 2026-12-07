# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation planned as a non-essential capability.

> **Status: Phase 10 — Offline-First Cloud & Community.** The repository ships
> a playable Pathmere overworld spread across two connected regions
> (`pathmere_village_1` ↔ `pathmere_village_2`) with three enterable building
> interiors (`pathmere_bakery`, `pathmere_cafe`, `pathmere_sans_shop`), animated
> protagonist and companion, declarative Aster and Nia NPCs, walk-up interaction
> triggers with JSON-backed dialogue, a multi-step Chapter 1 quest, an overworld
> HUD and an inventory shell, offline-first local save persistence through
> Drift/SQLite, a turn-based combat prototype with a Flame dodge-box arena, and
> an optional offline-first Online Hub. The Online Hub (`AppRoutes.online`)
> provides Sign in with Freebuff account registration/login with PEGI-7 parental
> consent controls, queued cloud save sync with SHA-256 checksummed
> `SaveEnvelopeCodec` envelopes and previous-backup fallback recovery, and a
> PEGI-7 moderated community strategy-tip feed. A pure-Dart `shelf` backend
> (`backend/`) plus Docker Compose and an AWS `10.0.0.0/16` VPC Terraform
> blueprint (`infra/aws/`) provide the cloud API and moderation worker. Door
> zones offer **Enter** outside a shop and **Exit** on the interior mat; a single
> save slot stores the live region, player position, item quantities and quest
> progress (`saveSchemaVersion = 3`), with **SAVE** in the inventory and
> **CONTINUE** / **ENTER PATHMERE** on the home screen. Enemy and ability JSON
> catalogs, status effects, item catalog content, puzzles, and audio beyond the
> opening soundtrack are still unimplemented. (The Corrupted Node overworld
> encounter in Pathmere Village 2 now launches battle on contact.)

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Local persistence | Drift + SQLite — single `primary` save slot, schema v3 with `quests_json` and `offline_sync_queue` |
| Cloud synchronisation | Offline-first optional sync: `SaveEnvelopeCodec` (XOR/base64 + SHA-256), queued flush/restore with previous-backup fallback, PEGI-7 moderated community tips |
| Data-driven content | JSON world, character, dialogue, quest and interior content (schema v1 codecs) |
| Combat | Pure-Dart turn engine plus a Flame dodge-box arena behind a debug encounter trigger |
| Tests | `flutter_test` — 636 tests; `backend` — 15 tests; 231 formatted Dart files |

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

**Phase 10 � Offline-First Cloud & Community.** Implemented:

- an optional, offline-safe **Online Hub** reachable from `HomeScreen` via
  `AppRoutes.online`, with **NEW GAME** and **CONTINUE** left instant and
  offline;
- `AuthController` registration/login with Freebuff JWT sessions and PEGI-7
  parental-consent controls for child accounts;
- `CloudSyncController` flushing a Drift v3 `offline_sync_queue`, uploading
  SHA-256 checksummed `SaveEnvelopeCodec` envelopes, and restoring cloud backups
  with automatic fallback to the previous verified backup on checksum failure;
- `CommunityHubController` with region filtering, approved-tip loading, and
  `Pegi7ContentFilter` blocking profanity/PII before submission;
- a pure-Dart `shelf` backend (`backend/`) with HMAC-SHA256 JWT auth,
  parental-consent gating, cloud save versioning and PEGI-7 moderation worker,
  plus Docker Compose and an AWS `10.0.0.0/16` VPC Terraform blueprint
  (`infra/aws/`).

Not implemented yet:

- JSON enemy and ability catalogs, status effects, and combat content beyond the
  single in-code debug encounter (no Chapter 1 boss);
- a second overworld enemy beyond the single in-code Corrupted Node placement
  (the **TEST BATTLE** button remains compiled out of release builds);
- puzzles;
- item catalog content (the restored catalog is empty, so no item stacks can be
  recreated yet) and item-effect resolution outside combat healing;
- additional save slots, save-slot selection UI;
- audio beyond the opening soundtrack;

See the architecture documents for the boundaries future phases must respect.
