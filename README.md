# Echoes of Logic

A 2D top-down pixel-art RPG for phones and tablets, built with Flutter and
Flame. Echoes of Logic is designed for offline play first, with optional cloud
synchronisation planned as a non-essential capability.

> **Status: Phase 1 — Foundation.** This repository contains the application
> shell, architecture boundaries, navigation, theming and test harness. No
> gameplay, characters, combat, quests, persistence or audio are implemented.

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | Flutter |
| Language | Dart |
| 2D game engine | Flame |
| Application state | Riverpod |
| Navigation | GoRouter |
| Future local persistence | Drift + SQLite (not yet added) |
| Data-driven content | JSON (not yet added) |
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

**Phase 1 — Project foundation and architecture scaffold** is delivered in this
phase and includes:

- the app boots to a placeholder home screen in landscape;
- Riverpod is installed at the root;
- GoRouter owns navigation;
- the Flame engine is hosted inside a Flutter screen through a controlled
  event boundary;
- the directory skeleton and architecture documents are in place;
- `flutter analyze` and `flutter test` pass.

Gameplay systems are intentionally absent. See the architecture documents for
the boundaries that future phases must respect.
