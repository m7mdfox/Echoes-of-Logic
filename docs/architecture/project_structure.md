# Project Structure

```
echoes_of_logic/
├── assets/
│   ├── images/
│   │   ├── characters/protagonist/{animations/body/{attack,idle,walk},animation/combat}/
│   │   ├── characters/aster/animation/idle/
│   │   ├── characters/nia/animation/idle/
│   │   ├── characters/turin/{animations/body/{idle,walk},animations/portraits,animations/reactions}/
│   │   ├── enemies/                       (reserved)
│   │   ├── environments/                  (reserved)
│   │   ├── items/                         (reserved)
│   │   ├── effects/                       (reserved)
│   │   └── ui/                            (reserved)
│   ├── maps/development/
│   ├── maps/regions/pathmere/
│   ├── audio/{music,sfx}/                 (reserved)
│   └── game_data/
│       ├── characters/
│       ├── dialogues/
│       ├── enemies/                       (reserved)
│       ├── items/                         (reserved)
│       ├── abilities/                     (reserved)
│       ├── quests/
│       └── puzzles/                       (reserved)
├── lib/
│   ├── main.dart
│   ├── app/{app.dart,loaders,providers,router}/
│   ├── core/{commands,constants,errors,events,extensions,utils}/
│   ├── game/{camera,characters,collision,components,effects,input,interaction,movement,world}/
│   ├── features/{characters,dialogue,exploration,inventory,quests,save}/
│   ├── features/{abilities,combat,navigation_map,progression,puzzles,status_effects}/ (reserved)
│   ├── data/{database,repositories,serialization,services}/
│   ├── services/assets/
│   └── ui/{overlays,screens,theme,widgets}/
├── test/{unit,widget,support,integration}/
├── integration_test/
├── docs/{architecture,design,development}/
│   └── design/chapter_1_story_brief.md
├── android/
├── ios/
├── pubspec.yaml
└── README.md
```

Empty leaf directories contain a `.gitkeep` file so the intended shape survives
version control. No placeholder Dart classes are generated: files appear only
when a real responsibility exists.

## `assets/`

Authored, non-code content. Fifteen folders are registered under
`flutter.assets` in `pubspec.yaml`: `maps/development/`,
`maps/regions/pathmere/`, `game_data/characters/`, `game_data/dialogues/`,
`game_data/quests/`, the three protagonist body-animation folders, Aster's and
Nia's idle folders, and Turin's body idle/walk, reaction and portrait folders.
Folders marked reserved below hold only a `.gitkeep`.

```
assets/
├── images/characters/protagonist/animations/body/{idle,walk,attack}/
├── images/characters/aster/animation/idle/
├── images/characters/nia/animation/idle/
├── images/characters/turin/animations/body/{idle,walk}/
├── images/characters/turin/animations/{reactions,portraits}/
├── maps/development/
├── maps/regions/pathmere/
└── game_data/{characters,dialogues,quests}/
```

| Path | Responsibility |
| --- | --- |
| `images/characters/protagonist/` | Player character sprites and animations |
| `images/characters/aster/` | Aster's directional idle atlases |
| `images/characters/nia/` | Nia's directional idle atlases |
| `images/characters/turin/` | Turin character sprites and animations |
| `images/enemies/` | Enemy sprites |
| `images/environments/` | Tilesets, props, terrain |
| `images/items/` | Item icons and world sprites |
| `images/effects/` | Visual effect frames |
| `images/ui/` | HUD, menu and overlay artwork |
| `maps/regions/pathmere/` | Tiled/JSON map data for the Pathmere region |
| `audio/music/` | Background music |
| `audio/sfx/` | Sound effects |
| `game_data/characters/` | Data-driven character definitions (`protagonist`, `turin`, `aster`, `nia`) |
| `game_data/enemies/` | Enemy definitions and stats |
| `game_data/items/` | Item definitions |
| `game_data/abilities/` | Ability definitions |
| `game_data/dialogues/` | Dialogue sequences (welcome sign, `aster_intro`, `nia_intro`) |
| `game_data/quests/` | Quest definitions (`pathmere_chapter_1`) |
| `game_data/puzzles/` | Puzzle definitions |

Register a new asset folder in `pubspec.yaml` when its first real files land, and
keep `game_data` JSON schema-validated by its codecs
(`WorldDefinitionJsonCodec`, `CharacterAnimationManifestJsonCodec`,
`DialogueSequenceJsonCodec`, `QuestDefinitionJsonCodec`).

## `lib/`

### `main.dart`

Composition entry point: binds Flutter, locks landscape orientation and starts
the `ProviderScope` application.

### `app/`

Application shell and wiring.

- `app.dart` — root `MaterialApp.router`, theme and router configuration.
- `router/app_router.dart` — builds the `GoRouter` graph and error screen;
  redirects and guards are reserved.
- `loaders/` — composition-layer adapters binding `lib/data` sources and
  decoders to `lib/game` contracts: `AssetCharacterAnimationResourcesLoader`
  (`CharacterAnimationResourcesLoader`) and `AssetMapImageLoader`
  (`MapImageLoader`).
- `providers/app_providers.dart` — `appRouterProvider`.
- `providers/game_providers.dart` — `gameEventBusProvider`,
  `gameCommandBusProvider`, `movementGateProvider`,
  `worldDefinitionRepositoryProvider`, `worldDefinitionProvider`,
  `mapImageLoaderProvider`, `dialogueRepositoryProvider`,
  `characterAnimationResourcesLoaderProvider`, `questRepositoryProvider`,
  `questDefinitionsProvider`, `questControllerProvider`, plus inventory and
  save providers.

### `core/`

Dependency-free primitives shared across layers.

- `commands/` — `GameCommand` contract, `GameCommandBus` and `MovementGate`.
- `constants/` — app metadata, route paths and save schema version.
- `errors/` — sealed `AppFailure` hierarchy used across layer boundaries.
- `events/` — `GameEvent` contract and `GameEventBus`.
- `extensions/` — small Dart extensions (reserved).
- `utils/` — pure helpers (reserved).

### `game/`

Everything owned by the Flame engine.

- `echoes_game.dart` — root `FlameGame`; builds the world from a
  `WorldDefinition`, spawns one NPC per `WorldNpcPlacement`, wires the joystick,
  player, Turin, camera and interaction tracker, subscribes to
  `GameCommandBus` and disposes transferred resources.
- `characters/` — `CharacterAnimationResources`, the
  `CharacterAnimationResourcesLoader` contract and
  `FlameCharacterAnimationAdapter`.
- `components/` — `PlayerComponent`, `TurinComponent` and `NpcComponent`.
- `world/` — world bounds/geometry adapters, solid obstacles, the
  `MapImageLoader` contract and the temporary placeholder backdrop and grid.
- `camera/` — `CameraBoundsBehavior` and its clamp.
- `input/` — the responsive `VirtualJoystick`.
- `collision/` — `PlayerCollisionResolver` (bounds and solids).
- `interaction/` — `InteractionProximityTracker` (entry/exit events).
- `movement/` — `PlayerMovement` and `CompanionFollow`.
- `effects/` — reserved for particles, screen effects and shaders.

The engine may depend on domain contracts; it must not import `lib/data`,
`lib/ui` or `lib/app`.

### `features/`

Vertical slices. Each feature will adopt the same internal shape as it gains
code:

```
features/<feature>/
  domain/        entities, rules, repository contracts (pure Dart)
  application/   Riverpod controllers and providers
```

Populated roots:

| Feature | Contents |
| --- | --- |
| `characters` | Animation domain: manifests, atlases, requirements, facings, portraits, reactions, validation |
| `exploration` | `WorldDefinition`, bounds, points, solids, interaction zones, `WorldNpcFacing`, `WorldNpcPlacement`, spawn validation, zone lookup |
| `dialogue` | `DialogueSequence`, `DialogueRepository` and `DialogueController` |
| `quests` | `QuestDefinition`, `QuestStep`, `QuestProgress`, `QuestStatus`, `QuestRepository` and `QuestController` |
| `inventory` | `ItemEffect`, `InventoryItem`, `InventoryStack`, `ItemCatalog` and `InventoryController` |
| `save` | `SaveItemEntry`, `SaveQuestEntry`, `GameSaveSnapshot`, `SaveRepository` and `SaveController` |

Still reserved (`.gitkeep` only): `abilities`, `combat`, `navigation_map`,
`progression`, `puzzles`, `status_effects`.

Features expose a small public surface (typically providers and domain
entities). Cross-feature imports go through `domain/` or presentation
providers, never through another feature's internal widgets.

### `data/`

Shared persistence and content infrastructure.

- `database/` — `SaveDatabase`, the codegen-free Drift database with its single
  `save_slots` table and `onCreate` migration; no DAOs exist.
- `models/` — persistence DTOs (reserved; save rows map straight to domain
  values, so no models exist yet).
- `datasources/` — local/remote data access (reserved).
- `repositories/` — `AssetWorldDefinitionRepository`,
  `AssetCharacterAnimationRepository`, `AssetCharacterImageRepository`,
  `AssetDialogueRepository`, `AssetQuestRepository` and
  `DriftSaveRepository`.
- `serialization/` — `WorldDefinitionJsonCodec`,
  `CharacterAnimationManifestJsonCodec`, `AsepriteAtlasJsonCodec`,
  `DialogueSequenceJsonCodec`, `QuestDefinitionJsonCodec` and the shared
  `json_reader` helpers.
- `services/` — `AssetByteSource` and `ImageDecoder`.

### `services/`

Platform capabilities behind interfaces.

- `assets/` — `AssetTextSource` implementations (`RootBundleAssetTextSource`)
  and the decoded `CharacterImageSet`.
- `audio/` — music and SFX playback (reserved).
- `save/` — save orchestration and slot management (reserved).
- `connectivity/` — network availability checks (reserved, future sync).
- `synchronization/` — optional cloud sync/outbox (reserved).

### `ui/`

Flutter presentation shared by features.

- `screens/` — top-level routes (`home`, `game`, `not_found`).
- `theme/` — colors and `ThemeData`.
- `overlays/` — `overworld_hud_overlay.dart`, `dialogue_overlay.dart`,
  `inventory_overlay.dart`.
- `widgets/` — reusable presentation widgets (reserved).

## `test/`

- `unit/` — 54 files: domain rules, codecs, repositories, controllers, buses,
  the Drift save repository and pure game helpers.
- `widget/` — 22 files: screens and widgets with Riverpod overrides.
- `support/` — shared test helpers (`character_animation_test_support.dart`,
  `fake_save_repository.dart`).
- `integration/` — reserved for app-level flows.
- `../integration_test/` — `integration_test` package suites run on a device
  (reserved).

The suite runs 482 tests across 180 formatted Dart files, all passing
(Phase 6B.1b baseline). Drift tests open `SaveDatabase` on
`NativeDatabase.memory()`, so no file or platform channel is needed.

## `docs/`

- `architecture/` — layer boundaries, structure and decisions.
- `design/` — art, narrative and systems design; includes
  `chapter_1_story_brief.md`, the canonical Chapter 1 source.
- `development/` — coding standards and workflow.

## Platform folders

`android/` and `ios/` are generated by Flutter. Project-specific changes:

- Android manifest: landscape orientation, display name.
- iOS `Info.plist`: landscape-only orientations, full-screen requirement,
  display name.

Application identifier is the placeholder `com.echoesoflogic.echoes_of_logic`
(Android) / matching iOS bundle identifier; replace it before store
distribution.
