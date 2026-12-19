# Project Structure

```
echoes_of_logic/
├── backend/
│   ├── bin/
│   ├── lib/src/
│   │   └── storage/
│   │       ├── postgres_backend_stores.dart
│   │       └── s3_save_archive_store.dart
│   ├── test/
│   │   └── s3_sigv4_test.dart
│   ├── Dockerfile
│   └── docker-compose.yml
├── infra/aws/
│   └── Terraform modules + README.md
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
│   │   └── ui/
│   ├── maps/development/
│   ├── maps/interiors/
│   ├── maps/regions/pathmere/
│   └── audio/{music,sfx}/
│   └── game_data/
│       ├── characters/
│       ├── dialogues/
│       │   ├── axiom_warden_intro.json
│       │   ├── nias_promise.json
│       │   └── pathmere_trader_intro.json
│       ├── enemies/
│       ├── abilities/
│       ├── items/
│       │   ├── logic_tonic.json
│       │   ├── stamina_cell.json
│       │   ├── holographic_map_device.json
│       │   └── nias_handmade_map.json
│       ├── quests/
│       └── puzzles/
│           ├── pathmere_navigation_station.json
│           ├── pathmere_navigation_relay_2.json
│           └── pathmere_navigation_core_3.json
├── lib/
│   ├── main.dart
│   ├── app/{app.dart,loaders,providers,router}/
│   ├── core/{commands,constants,crypto,errors,events,extensions,filters,utils}/
│   ├── game/{camera,characters,collision,combat,components,effects,input,interaction,movement,scene,world}/
│   ├── features/{characters,combat,dialogue,exploration,inventory,online,puzzles,quests,save,settings}/
│   │   ├── combat/domain/combat_act_definition.dart
│   │   └── combat/domain/status_effect.dart
│   ├── features/puzzles/{domain,application}/
│   │   ├── domain/{direction,circuit_piece_type,placed_piece,circuit_cell,circuit_evaluation,circuit_evaluator,navigation_station_sequence,puzzle_definition,puzzle_repository}.dart
│   │   └── application/puzzle_controller.dart
│   ├── features/{abilities,navigation_map,progression}/ (reserved)
│   ├── data/{database,repositories,serialization,services}/
│   ├── services/{assets,audio}/
│   └── ui/{overlays,screens,theme,widgets}/
├── test/{unit,widget,support,integration}/
│   ├── unit/boss_combat_test.dart
│   └── widget/boss_encounter_test.dart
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

Authored, non-code content. Registered folders under `flutter.assets` in
`pubspec.yaml` include `maps/development/`, `maps/interiors/`,
`maps/regions/pathmere/`, `game_data/characters/`, `game_data/dialogues/`,
`game_data/enemies/`, `game_data/abilities/`, `game_data/items/`,
`game_data/quests/`, `game_data/puzzles/`, the three protagonist body-animation folders, Aster's and
Nia's idle folders, Turin's body idle/walk, reaction and portrait folders,
`audio/music/`, `images/ui/` and `menus/`. Folders marked reserved below hold
only a `.gitkeep` or no files at all.

```
assets/
├── images/characters/protagonist/animations/body/{idle,walk,attack}/
├── images/characters/aster/animation/idle/
├── images/characters/nia/animation/idle/
├── images/characters/turin/animations/body/{idle,walk}/
├── images/characters/turin/animations/{reactions,portraits}/
├── maps/development/
├── maps/interiors/
├── maps/regions/pathmere/
└── game_data/{characters,dialogues,enemies,abilities,items,quests,puzzles}/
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
| `maps/regions/pathmere/` | World definitions and map art for `pathmere_village_1` and `pathmere_village_2` |
| `maps/interiors/` | The three enterable interiors: `bakery.png` (310x226), `cafe.png` (317x237), `sans.png` (455x236), their LibreSprite atlas JSONs, and the `{bakery,cafe,sans}_world.json` definitions |
| `audio/music/` | Background music |
| `audio/sfx/` | Sound effects |
| `game_data/characters/` | Data-driven character definitions (`protagonist`, `turin`, `aster`, `nia`) |
| `game_data/enemies/` | JSON enemy definitions and stats |
| `game_data/items/` | JSON item definitions (consumables and key items) |
| `game_data/abilities/` | JSON combat ability definitions |
| `game_data/dialogues/` | Dialogue sequences (welcome sign, `aster_intro`, `nia_intro`, `axiom_warden_intro`, `nias_promise`) |
| `game_data/quests/` | Quest definitions (`pathmere_chapter_1`, five steps) |
| `game_data/puzzles/` | Circuit puzzle definitions (`pathmere_navigation_station.json`, `pathmere_navigation_relay_2.json`, `pathmere_navigation_core_3.json`, schema v2) |

Register a new asset folder in `pubspec.yaml` when its first real files land, and
keep `game_data` JSON schema-validated by its codecs
(`WorldDefinitionJsonCodec`, `CharacterAnimationManifestJsonCodec`,
`DialogueSequenceJsonCodec`, `QuestDefinitionJsonCodec`,
`PuzzleDefinitionJsonCodec`).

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
  `questDefinitionsProvider`, `questControllerProvider`, item catalogs, plus
  inventory and save providers.
- `providers/debug_providers.dart` — first-battle Mercy tutorial state and the
  debug invincibility switch.

### `core/`

Dependency-free primitives shared across layers.

- `commands/` — `GameCommand` contract, `GameCommandBus` and `MovementGate`.
- `constants/` — app metadata, route paths and save schema version.
- `crypto/` — `SaveEnvelopeCodec` (XOR/base64 + SHA-256) for cloud save envelopes.
- `errors/` — sealed `AppFailure` hierarchy used across layer boundaries.
- `filters/` — `Pegi7ContentFilter` for PEGI-7 safety checks.
- `events/` — `GameEvent` contract and `GameEventBus`.
- `extensions/` — small Dart extensions (reserved).
- `utils/` — pure helpers (reserved).

### `game/`

Everything owned by the Flame engine.

- `echoes_game.dart` — root `FlameGame`; builds the world from a
  `WorldDefinition`, sizes the map sprite from its bounds, spawns one NPC per
  `WorldNpcPlacement`, wires the joystick, player, Turin, camera and interaction
  tracker, performs scene transitions, subscribes to `GameCommandBus` and
  disposes transferred resources.
- `scene/` — `SceneFade` (fade timing), `SceneFadeOverlay`, the `SceneLoader` /
  `LoadedScene` contract, and `SceneTransition` (target world, entry point,
  arrival facing) shared by edge links and door zones; `scene_loader.dart` is
  also where `pathmereSceneLinks` is declared.
- `combat/` — `DodgeArenaGame` plus `DodgeBoxComponent`, `SoulComponent` and
  `ProjectileComponent`; timing and rendering only, stepping a domain
  `DodgeSimulation`.
- `characters/` — `CharacterAnimationResources`, the
  `CharacterAnimationResourcesLoader` contract and
  `FlameCharacterAnimationAdapter`.
- `components/` — `PlayerComponent`, `TurinComponent`, `NpcComponent`,
  `OverworldEnemyComponent`, `ItemPickupComponent` and
  `PuzzleStationComponent` (the Central Navigation Station signal light with
  live corrupted/repaired states).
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
| `exploration` | `WorldDefinition`, bounds, points, solids, interaction zones, `WorldNpcFacing`, `WorldNpcPlacement`, `WorldEnemyPlacement`, `WorldSize`, spawn validation, zone lookup |
| `dialogue` | `DialogueSequence`, `DialogueRepository` and `DialogueController` |
| `quests` | `QuestDefinition`, `QuestStep`, `QuestProgress`, `QuestStatus`, `QuestRepository` and `QuestController` |
| `inventory` | `ItemDefinition`, `ItemJsonCodec` consumers, `ItemEffect`, `InventoryItem`, `InventoryStack`, `ItemCatalog` and `InventoryController` with coins and purchases |
| `combat` | `IStatusEffect`, `CombatantStats`, `CombatPhase`, `CombatAction`, `CombatSkillDefinition`, `CombatActDefinition`, `AttackPatternDefinition`, `EnemyDefinition`, JSON content contracts, `CombatState`, `CombatEngine`, `DodgeSimulation`, `pathmereBoss`, `encounterForEnemyId` (registry) and `CombatController` |
| `settings` | `SettingsController` (dialogue font scale and key bindings) |
| `save` | `SaveItemEntry`, `SaveQuestEntry`, `GameSaveSnapshot`, `SaveRepository`, `SaveController` and `slot_1_previous` fallback |
| `online` | Freebuff auth sessions, cloud save sync queue, PEGI-7 content filter, community posts, `OnlineHubScreen` |
| `puzzles` | Grid circuit routing: `Direction`, `CircuitPieceType`, `PlacedPiece`, `CircuitCell`, `CircuitEvaluation`, `CircuitEvaluator`, `PuzzleDefinition`, `navigationStationPuzzleIds`, `PuzzleRepository`, `PuzzleController` |

Still reserved (`.gitkeep` only): `navigation_map`, `progression`.
Combat status effects live in `combat/domain/status_effect.dart`; enemy and
ability JSON loaders live in `data/repositories/`.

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
  `AssetDialogueRepository`, `AssetQuestRepository`, `AssetEnemyRepository`,
  `AssetAbilityRepository`, `AssetItemRepository`, `AssetPuzzleRepository`,
  `DriftSaveRepository` and `DriftOfflineSyncRepository`.
- `serialization/` — `WorldDefinitionJsonCodec`,
  `CharacterAnimationManifestJsonCodec`, `AsepriteAtlasJsonCodec`,
  `DialogueSequenceJsonCodec`, `QuestDefinitionJsonCodec`,
  `EnemyDefinitionJsonCodec`, `CombatAbilityJsonCodec`, `ItemJsonCodec`,
  `PuzzleDefinitionJsonCodec` (schema v2) and the shared `json_reader` helpers.
- `services/` — `AssetByteSource` and `ImageDecoder`.

### `services/`

Platform capabilities behind interfaces.

- `assets/` — `AssetTextSource` implementations (`RootBundleAssetTextSource`)
  and the decoded `CharacterImageSet`.
- `audio/` — `opening_soundtrack.dart`, the menu soundtrack playback wired at
  app start. Music/SFX beyond it are reserved.
- `save/` — save orchestration and slot management (reserved).
- `connectivity/` — network availability checks (reserved, future sync).
- `synchronization/` — optional cloud sync/outbox (reserved).

### `ui/`

Flutter presentation shared by features.

- `screens/` — top-level routes (`home`, `game`, `battle`, `online_hub`, `not_found`).
- `theme/` — colors and `ThemeData`.
- `overlays/` — `overworld_hud_overlay.dart`, `dialogue_overlay.dart`,
  `inventory_overlay.dart`, `trader_shop_overlay.dart`, `puzzle_overlay.dart`
  with `circuit_board.dart` and `circuit_piece_icon.dart`, `settings_overlay.dart`
  and `debug_qa_overlay.dart`.
- `widgets/` — `battle_hud.dart` (HP/Stamina/Spare bars, action buttons,
  terminal banners), `attack_telegraph.dart`, `mercy_tutorial_card.dart` and
  `opening_sequence.dart`.

## `test/`

- `unit/` — 88 files: domain rules, codecs, repositories, controllers, buses,
  the Drift save repository, combat/dodge rules, boss combat and ACT rules,
  enemy placement and encounter registry, and pure game helpers, including
  `boss_combat_test.dart`.
- `widget/` — 45 files: screens and widgets with Riverpod overrides, including
  `battle_screen_test.dart`, `door_transition_test.dart`,
  `scene_transition_test.dart`, `echoes_game_enemy_test.dart`,
  `boss_encounter_test.dart` and `game_screen_encounter_test.dart`, which drive
  the real Pathmere content.
- `support/` — shared test helpers (`character_animation_test_support.dart`,
  `fake_save_repository.dart`).
- `integration/` — reserved for app-level flows.
- `../integration_test/` — `integration_test` package suites run on a device
  (reserved).

The suite runs 851 Flutter tests across 338 formatted Dart files, plus 17
backend tests including `backend/test/s3_sigv4_test.dart`, all passing
(Phase 18B). Drift tests open `SaveDatabase` on
`NativeDatabase.memory()`, so no file or platform channel is needed. SRS
coverage includes the attack telegraph, first-battle Mercy tutorial, settings
font scale and keybind remapping, `slot_1_previous` fallback recovery, and the
debug QA commands.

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
