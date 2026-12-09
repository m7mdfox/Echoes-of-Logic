# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation available as a non-essential capability.

> **Status: Phase 12 — Axiom Warden Boss, Save Persistence & Live AWS S3.**
> The repository ships a playable Pathmere overworld spread across two connected
> regions (`pathmere_village_1` ↔ `pathmere_village_2`) with three enterable
> building interiors (`pathmere_bakery`, `pathmere_cafe`, `pathmere_sans_shop`),
> an animated protagonist and companions, declarative Aster and Nia NPCs,
> walk-up interaction triggers with JSON-backed dialogue, and a four-step
> Chapter 1 quest. The Chapter 1 finale is in place: walking to the far-left
> western transit node in `pathmere_village_2` plays the `axiom_warden_intro`
> dialogue, then opens the multi-pose **Axiom Warden** boss battle
> (`Boss.png` / `Boss.json`, five poses). Victory or a spare completes the
> `defeat_axiom_warden` objective. A redesigned twilight-slate `HomeScreen` and
> `OnlineHubScreen` frame the game, the Online Hub provides account, cloud sync
> and PEGI-7 community tabs, and the live AWS S3 save archive is verified in
> `eu-north-1`. Local saves use schema `saveSchemaVersion = 4` and persist
> defeated overworld placements through `GameSaveSnapshot.defeatedEnemyIds`,
> Drift and S3 `SaveEnvelopeCodec` envelopes, so a reloaded or cloud-restored
> save cannot respawn a defeated enemy. The Android emulator reaches the local
> backend through `10.0.2.2:8080`.

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Local persistence | Drift + SQLite — single `primary` save slot, schema v4 with `quests_json`, `defeated_enemies_json` and `offline_sync_queue` |
| Cloud synchronisation | Offline-first optional sync: `SaveEnvelopeCodec` (XOR/base64 + SHA-256), queued flush/restore with previous-backup fallback, live AWS S3 archive in `echoes-of-logic-bucket` (`eu-north-1`), PEGI-7 moderated community tips |
| Data-driven content | JSON world, character, dialogue, quest and interior content (schema v1 codecs) |
| Combat | Pure-Dart turn engine with multi-pose boss art plus a Flame dodge-box arena |
| Tests | `flutter_test` — 701 tests; `backend` — 17 tests; 271 formatted Dart files |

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

**Phase 12 — Axiom Warden Boss, Save Persistence & Live AWS S3.** Implemented:

- a redesigned twilight-slate **HomeScreen** and **OnlineHubScreen**, with
  **NEW GAME** and **CONTINUE** still instant and offline;
- the **Axiom Warden** boss at `village_2_far_left_boss` in
  `pathmere_village_2` at `(-735, 0)`, using the five-pose `Boss.png` /
  `Boss.json` art, 64 HP, two attack patterns and three `ACT` choices
  (`Analyze Axiom`, `Stabilize Core`, `Reason`);
- the `axiom_warden_intro.json` pre-boss dialogue, played before
  `BattleScreen`, and the Chapter 1 `defeat_axiom_warden` quest objective;
- defeated-enemy persistence: `GameSaveSnapshot.defeatedEnemyIds` stores
  resolved overworld placement ids, Drift schema v4 writes
  `defeated_enemies_json`, and `SaveEnvelopeCodec` includes the same ids for
  S3 cloud saves;
- an optional, offline-safe **Online Hub** reachable from `HomeScreen` via
  `AppRoutes.online`, with **NEW GAME** and **CONTINUE** left instant and
  offline;
- `AuthController` registration/login with Freebuff JWT sessions and PEGI-7
  parental-consent controls for child accounts;
- `CloudSyncController` flushing a Drift v4 `offline_sync_queue`, uploading
  SHA-256 checksummed `SaveEnvelopeCodec` envelopes, and restoring cloud backups
  with automatic fallback to the previous verified backup on checksum failure;
- `CommunityHubController` with region filtering, approved-tip loading, and
  `Pegi7ContentFilter` blocking profanity/PII before submission;
- a pure-Dart `shelf` backend (`backend/`) with HMAC-SHA256 JWT auth,
  parental-consent gating, PostgreSQL and S3 storage adapters, cloud save
  versioning and a PEGI-7 moderation worker, plus Docker Compose and an AWS
  `10.0.0.0/16` VPC Terraform blueprint (`infra/aws/`);
- verified live S3 save archive in `echoes-of-logic-bucket` (`eu-north-1`),
  reached by the Android emulator through `10.0.2.2:8080`.

Chapter 1 story work still remaining:

- Holographic Map Device and Nia's Handmade Map key items;
- the Central Navigation Station logic puzzle in `Village_2`.

Other systems not implemented yet:

- JSON enemy and ability catalogs beyond the in-code `watercooler` and
  `pathmere_boss` encounters;
- puzzles;
- item catalog content (the restored catalog is empty, so no item stacks can be
  recreated yet) and item-effect resolution outside combat healing;
- additional save slots and save-slot selection UI;
- audio beyond the opening soundtrack.

See the architecture documents for the boundaries future phases must respect.
