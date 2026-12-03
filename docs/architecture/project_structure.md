# Project Structure

```
echoes_of_logic/
├── assets/
│   ├── images/
│   │   ├── characters/{protagonist,turin}/
│   │   ├── enemies/
│   │   ├── environments/
│   │   ├── items/
│   │   ├── effects/
│   │   └── ui/
│   ├── maps/regions/pathmere/
│   ├── audio/{music,sfx}/
│   └── game_data/{characters,enemies,items,abilities,dialogues,quests,puzzles}/
├── lib/
│   ├── main.dart
│   ├── app/
│   ├── core/
│   ├── game/
│   ├── features/
│   ├── data/
│   ├── services/
│   └── ui/
├── test/{unit,widget,integration}/
├── integration_test/
├── docs/{architecture,design,development}/
├── android/
├── ios/
├── pubspec.yaml
└── README.md
```

Empty leaf directories contain a `.gitkeep` file so the intended shape survives
version control. No placeholder Dart classes are generated: files appear only
when a real responsibility exists.

## `assets/`

Authored, non-code content. Folders are reserved; no assets are shipped yet and
therefore nothing is registered under `flutter.assets` in `pubspec.yaml`.

| Path | Responsibility |
| --- | --- |
| `images/characters/protagonist/` | Player character sprites and animations |
| `images/characters/turin/` | Turin character sprites and animations |
| `images/enemies/` | Enemy sprites |
| `images/environments/` | Tilesets, props, terrain |
| `images/items/` | Item icons and world sprites |
| `images/effects/` | Visual effect frames |
| `images/ui/` | HUD, menu and overlay artwork |
| `maps/regions/pathmere/` | Tiled/JSON map data for the Pathmere region |
| `audio/music/` | Background music |
| `audio/sfx/` | Sound effects |
| `game_data/characters/` | Data-driven character definitions |
| `game_data/enemies/` | Enemy definitions and stats |
| `game_data/items/` | Item definitions |
| `game_data/abilities/` | Ability definitions |
| `game_data/dialogues/` | Dialogue trees |
| `game_data/quests/` | Quest definitions |
| `game_data/puzzles/` | Puzzle definitions |

Add assets to `pubspec.yaml` when the first real files land, and keep
`game_data` JSON schema-validated by loaders.

## `lib/`

### `main.dart`

Composition entry point: binds Flutter, locks landscape orientation and starts
the `ProviderScope` application.

### `app/`

Application shell and wiring.

- `app.dart` — root `MaterialApp.router`, theme and router configuration.
- `router/app_router.dart` — builds the `GoRouter` graph, error screen and,
  later, redirects/guards.
- `providers/` — application-scoped Riverpod providers (`appRouterProvider`,
  `gameEventBusProvider`) and the future UI→game command controller.

### `core/`

Dependency-free primitives shared across layers.

- `constants/` — app metadata, route paths and save schema version.
- `errors/` — sealed `AppFailure` hierarchy used across layer boundaries.
- `events/` — `GameEvent` contract and `GameEventBus`.
- `extensions/` — small Dart extensions (reserved).
- `utils/` — pure helpers (reserved).

### `game/`

Everything owned by the Flame engine.

- `echoes_game.dart` — root `FlameGame`; currently an empty world shell.
- `components/` — reusable Flame components.
- `world/` — world composition and loading.
- `camera/` — camera follow, bounds and shake.
- `input/` — virtual joystick and gesture adapters.
- `collision/` — hitboxes, layers and response.
- `effects/` — particles, screen effects and shaders.

The engine may depend on domain contracts; it must not import `lib/data`,
`lib/ui` or `lib/app`.

### `features/`

Vertical slices. Each feature will adopt the same internal shape as it gains
code:

```
features/<feature>/
  domain/        entities, rules, repository contracts
  data/          feature-specific DTOs/mappers (if not shared)
  presentation/  providers, screens, widgets
```

Phase 1 reserves the following empty feature roots: `exploration`,
`characters`, `dialogue`, `quests`, `combat`, `inventory`, `abilities`,
`status_effects`, `progression`, `puzzles`, `navigation_map`.

Features expose a small public surface (typically providers and domain
entities). Cross-feature imports go through `domain/` or presentation
providers, never through another feature's internal widgets.

### `data/`

Shared persistence and content infrastructure.

- `database/` — Drift database, tables, DAOs and migrations (future).
- `models/` — persistence DTOs.
- `repositories/` — implementations of domain repository contracts.
- `datasources/` — local/remote data access, JSON loaders.
- `serialization/` — encode/decode helpers and schema versions.

### `services/`

Platform capabilities behind interfaces.

- `audio/` — music and SFX playback.
- `save/` — save orchestration and slot management.
- `assets/` — asset catalogue, text access and decoded character image sets.
- `connectivity/` — network availability checks (future sync).
- `synchronization/` — optional cloud sync/outbox (future).

### `ui/`

Flutter presentation shared by features.

- `screens/` — top-level routes (`home`, `game`, `not_found`).
- `widgets/` — reusable presentation widgets.
- `theme/` — colors and `ThemeData`.
- `overlays/` — HUD/dialogue/menu widgets drawn above the game.

## `test/`

- `unit/` — pure Dart tests (domain, mappers, event contracts).
- `widget/` — screens and widgets with Riverpod overrides.
- `integration/` — app-level flows that need more than a widget test.
- `../integration_test/` — `integration_test` package suites run on a device.

Current tests: `game_event_bus_test.dart` (unit) and `app_boot_test.dart`
(widget).

## `docs/`

- `architecture/` — layer boundaries, structure and decisions.
- `design/` — art, narrative and systems design (reserved).
- `development/` — coding standards and workflow.

## Platform folders

`android/` and `ios/` are generated by Flutter. Project-specific changes:

- Android manifest: landscape orientation, display name.
- iOS `Info.plist`: landscape-only orientations, full-screen requirement,
  display name.

Application identifier is the placeholder `com.echoesoflogic.echoes_of_logic`
(Android) / matching iOS bundle identifier; replace it before store
distribution.
