# Session Handoff

Last updated: 2026-12-18 (Phase 18 — Multi-Stage Navigation Station)

- Branch: `main`.
- Phase 13 commit: `d56143b4f4252b7b499c406fbcdd41125eece2d3` — extensible
  `IStatusEffect` system and JSON enemy/ability catalogs.
- Phase 14 commit: `ce7f7d7d94c83408d76e2c01d99dc2614f91ea6e` — JSON item
  catalog, overworld pickups, inventory and battle consumables, and Pathmere
  Trader shop.
- Phase 15 commit: `409dc43d968e8d383e489ef36064a1ede4157a55` — attack
  telegraph, Mercy tutorial, Settings overlay, local save backup, and debug QA
  overlay.
- Working tree: contains the uncommitted Phase 16A–18B changes; nothing was
  committed or pushed.
- Origin: local `main` is ahead of `origin/main`; nothing was pushed.
- Validation baseline: `dart format lib test` reports 338 files (0 changed),
  `flutter analyze` reports `No issues found!`, and `flutter test` reports 851
  passing tests. The 17 backend tests are unchanged.
- Live cloud save archive: `echoes-of-logic-bucket` in `eu-north-1`, verified
  through the local backend. Android emulator host routing is `10.0.2.2:8080`.

## Phase 18A–18B handoff

- **Trigger relocation** — `pathmere_village_2.json` places the
  `navigation_station_console` interaction zone at `(0, -236)`, between Aster
  and Nia in the Central Navigation Station courtyard. The zone maps to
  `pathmere_navigation_station` with the prompt `Repair`.
- **`PuzzleStationComponent`** — `lib/game/components/puzzle_station_component.dart`
  draws a procedural signal light at the zone centre. It pulses amber-red in
  the corrupted state and changes to a slower cyan-green pulse after
  `MarkPuzzleSolved(navigationStationId)`. `EchoesGame(initialSolvedPuzzleIds:)`
  seeds the repaired state on restore, so the light matches saved progress.
- **3-stage sequence** — `navigationStationPuzzleIds` orders
  `pathmere_navigation_station`, `pathmere_navigation_relay_2` and
  `pathmere_navigation_core_3`. `PuzzleController.openNavigationStation()`
  opens the first unsolved circuit, or the completed core for inspection.
- **Overlay UX** — `PuzzleOverlay` shows `STAGE n/3` with a per-stage
  progress list. After a stage passes, the submit action becomes `NEXT PUZZLE`.
  When all three stages are solved, the overlay shows `STATION REPAIRED`.
- **Immediate save per stage** — `GameScreen` calls `flushAutosave()` when each
  stage passes, writing the solved puzzle id to Drift schema v6
  `solved_puzzles_json` at once. Restored saves keep each solved stage solved.
- **Ending gate** — `repair_navigation_station` advances only when all three
  circuits are solved, and closing the overlay then opens
  `nias_promise.json`. A restored save that already repaired the station does
  not replay the ending.

## Phase 16A–17B handoff

### Phase 16A–16C — circuit puzzle system

- `lib/features/puzzles/domain/` defines the pure-Dart grid circuit model:
  `Direction`, `CircuitPieceType`, `PlacedPiece`, `CircuitCell`,
  `CircuitEvaluation`, the breadth-first `CircuitEvaluator` and
  `PuzzleDefinition`. Pieces rotate, obstacles block cells, inventory is limited,
  and the routed signal must equal the target signal.
- `PuzzleDefinitionJsonCodec` reads schema v2 content and
  `AssetPuzzleRepository` loads `assets/game_data/puzzles/` — now populated with
  `pathmere_navigation_station.json`, a 7x4 grid. `solvedPuzzleIds` persists
  through the save layer.
- `PuzzleController` owns piece selection, placement, rotation, removal, reset,
  submit and solved ids. `PuzzleOverlay` renders the board via `CircuitBoard`
  and `CircuitPieceIcon`.
- `WorldInteractionZone.puzzle(...)` and `InteractionAvailable.puzzleId`
  connect a walk-up zone to the overlay. `pathmere_village_2` adds the
  `navigation_station_console` zone.
- Save schema version 6 adds `party_json` and `solved_puzzles_json` in Drift,
  and `SaveEnvelopeCodec` carries `solvedPuzzleIds` in cloud saves.
- `pathmere_chapter_1` has five steps: `read_welcome_sign`, `talk_to_aster`,
  `talk_to_nia`, `defeat_axiom_warden` and `repair_navigation_station`. Solving
  the console and closing the overlay opens `nias_promise.json`
  (`hear_nias_promise`), completing Chapter 1.

### Phase 17B — analyzer and test cleanup

- Fixed all 8 analyzer diagnostics: removed unused imports in `BattleScreen` and
  `GameScreen`, used super parameters in the five audio soundtracks, and sorted
  imports in `inventory_and_trader_test.dart`.
- Fixed 9 failing tests: updated two stale interaction-zone expectations for the
  new puzzle/pickup zones, and disposed `ProviderContainer` inline in six widget
  tests so pending autosave timers never outlive the test body.
- Validation after the fixes: `dart format lib test` 334 files (0 changed),
  `flutter analyze` 0 issues, `flutter test` 844 passed.

## Phase 13–15 handoff

### Phase 13 — status effects and JSON combat catalogs

- `lib/features/combat/domain/status_effect.dart` defines `IStatusEffect` with
  timed poison, sleep and defense changes. The engine ticks effects each turn
  and reports expiration in the battle message.
- `EnemyDefinitionJsonCodec` and `CombatAbilityJsonCodec` load authored content
  from `assets/game_data/enemies/` and `assets/game_data/abilities/` with the
  in-code fixtures as a synchronous offline fallback.

### Phase 14 — items, pickups, inventory and shop

- `ItemDefinition`, `ItemJsonCodec` and `AssetItemRepository` load four items:
  Logic Tonic, Stamina Cell, the Holographic Map Device and Nia's Handmade Map.
- `WorldDefinitionJsonCodec` accepts pickup zones. `EchoesGame` draws a glowing
  rune and `CollectItemPickup` removes it. `GameSaveSnapshot.collectedPickupIds`
  makes collections durable.
- `pathmere_village_1` holds a Logic Tonic pickup and the Pathmere Trader;
  `pathmere_village_2` holds a Stamina Cell pickup. Key items are awarded once
  after the Aster and Nia dialogues.
- `InventoryController` owns stacks and coins. `purchase`/`spendCoins` reject
  insufficient funds, so the balance can never go below zero. The Trader sells
  both consumables.
- The inventory overlay shows coins, quantities, descriptions and key items.
  The battle ITEM menu lists usable items with HP/TP restore previews, consumes
  one unit and advances the turn.
- Schema `saveSchemaVersion = 5` adds `coins` and `collected_pickups_json`.

### Phase 15 — SRS usability, reliability and testability

- `AttackTelegraph` displays `INCOMING ATTACK!` for a deterministic 500 ms
  before the dodge arena and projectiles appear.
- `MercyTutorialCard` explains ACT/MERCY on the first battle of the session.
- `SettingsController` stores four dialogue font scales and remappable Interact,
  Inventory and Pause keys. `SettingsOverlay` is reachable from `HomeScreen` and
  the overworld HUD. `DialogueOverlay` applies the scale, and `GameScreen` applies
  the key bindings.
- `DriftSaveRepository` preserves the prior valid row as `slot_1_previous` before
  each save and restores it when the primary save fails integrity decoding.
  Delete removes both rows.
- The `kDebugMode` `DebugQaOverlay` supports `/give <itemId>`,
  `/encounter <enemyId>`, an invincibility toggle and region warps. Invincibility
  holds party HP at 1 and converts a defeat result back to a player turn.
- SRS coverage is complete for `US-NFR-USAB-001`, `003`, `004`, `005`,
  `US-NFR-TEST-001`–`005`, `US-NFR-REL-004` and `US-NFR-SCAL-001`.

## Phase 12 handoff

- **Boss encounter** — `pathmere_village_2` places `village_2_far_left_boss`
  at `(-735, 0)`, resolving to `pathmere_boss` (**Axiom Warden**). The encounter
  uses the five-pose `Boss.png` / `Boss.json` art (78x75 frames; `idle` frames
  0-3, `cast` frame 4), 64 HP, 100 Spare, and patterns `axiom_sweep` and
  `warden_converge`.
- **ACT mechanic** — `CombatActDefinition` makes ACT authored content. Axiom
  Warden offers `Analyze Axiom` (`analyze_axiom`), `Stabilize Core`
  (`stabilize_core`) and `Reason` (`reason`), each worth 35 Spare. Three acts
  reach the spare threshold; victory or a spare both end the encounter.
- **Pre-boss dialogue** — `assets/game_data/dialogues/axiom_warden_intro.json`
  is played through `DialogueController.openAndWait` before `BattleScreen`.
  Turin warns about the corrupted western transit node and quotes the Warden's
  routing error. Closing early re-arms the boss without starting a battle.
- **Chapter 1 completion** — `pathmere_chapter_1.json` now has the fourth step
  `defeat_axiom_warden` with objective “Stabilize or defeat the Axiom Warden at
  West Pathmere”. A `victory` or `spared` result advances/completes it through
  `QuestController`, so the HUD clears the objective.
- **Defeated-enemy persistence** — `GameSaveSnapshot.defeatedEnemyIds` stores
  resolved placement ids. `SaveController` writes sorted ids;
  `DriftSaveRepository` reads/writes `defeated_enemies_json`; schema
  `saveSchemaVersion = 4` adds the column through `onUpgrade`. The same ids are
  in `SaveEnvelopeCodec` under `defeatedEnemyIds`. `EchoesGame` seeds
  `initialDefeatedEnemyIds` before spawning, and `GameScreen` mirrors restored
  ids into `defeatedEnemyPlacementIdsProvider`, so the boss stays gone after a
  local or S3 restore.
- **Tests added** — boss combat/ACT rules (`test/unit/boss_combat_test.dart`),
  intro-then-battle and quest completion (`test/widget/boss_encounter_test.dart`),
  restored-boss suppression (`test/widget/echoes_game_enemy_test.dart`), and
  snapshot/envelope/Drift round trips including the legacy `[]` default.
- **Live S3 verification** — bucket `echoes-of-logic-bucket` (`eu-north-1`).
  The smoke test registered a user, uploaded `slot_1`, fetched identical
  payload and checksum, submitted an approved post, and verified
  `s3://echoes-of-logic-bucket/4947fbed917d1062b5180096b4cc5468/slot_1/latest.json`.
  The test object was removed afterwards.
- **AWS Organization SCP** — user `fox` in account `773005956465` remains
  subject to SCP
  `arn:aws:organizations::506192652778:policy/o-akvomesqda/service_control_policy/p-1ng36cgw`.
  Existing buckets work; `s3:CreateBucket` is denied, and ECR/EC2/ECS/RDS/
  ElastiCache actions are denied. `echoes-of-logic-bucket` is the usable
  archive.
- **UI** — `HomeScreen` and `OnlineHubScreen` use the redesigned twilight-slate
  presentation.

### Remaining Chapter 1 story work

From `docs/design/chapter_1_story_brief.md`
(`Echoes_of_Logic_Chapter_1_Story_Brief.docx`):

1. Implement the Central Navigation Station logic puzzle in `Village_2`.

## How to use this document

This is a continuity aid, not a specification. A future agent must read
`AGENTS.md`, inspect the relevant source, and verify state with `git status` /
`git log` before acting. If this document and the code disagree, the code and
`AGENTS.md` take precedence.

## Confirmed decisions

Approved in `AGENTS.md`; do not change without explicit permission.

- **Project:** *Echoes of Logic*, a 2D top-down pixel-art RPG for Android and iOS
  phones and tablets, landscape only.
- **Stack:** Flutter, Dart, Flame, Riverpod, GoRouter; Drift/SQLite for future
  local persistence; JSON for game content. New dependencies need justification.
- **Controls:** virtual joystick for world movement; a separate joystick is
  planned for combat dodging. Defeat occurs at zero health.
- **Protagonist:** based on the supplied blue sprite's original outfit and visual
  identity; appearance is customizable; the wrist device is the planned
  signature artifact.
- **Turin:** a separate, friendly companion who follows the protagonist; his
  scarf is his signature accessory.
- **World:** Pathmere is the initial development region. Final assets follow the
  approved Character Design Bible.
- **Canonical regions:** Order Kingdom (algorithms/computational thinking), Logic
  Palace (logic/decision making), Cycle Forest (loops/repetition), Creation
  Factory (functions/variables/data). The Chapter 1 Story Brief is canonical;
  the project report's conflicting structure is superseded.
- **Systems:** items are consumed from inventory to apply configured effects;
  quests come from dialogue; puzzle mechanics are not finalized.
- **Persistence:** offline-first; local saves are primary; cloud sync is a future,
  optional feature.
- **Protagonist overworld idle (decided 2026-12-04, implemented in Phase 3A.6):**
  standing in the overworld uses the four one-frame directional idles committed in
  `e1152c8`. They are the intended final idle artwork and are **deliberately
  static**, not placeholders for a future animated idle. The original
  non-directional combat `idle` entry stays in the manifest but is no longer
  requested by the player.
- **Protagonist sprite usage (decided 2026-12-04):** the protagonist sprite is
  stated by the user to be free to use.
- **Art reference:** the Character Design Bible is referenced as canonical but is
  not present in `docs/design/`; final assets must still follow it.

## Phase 2D world definition contract

`lib/features/exploration/domain/` owns the format-independent world contract. It
is pure Dart: no Flutter, `dart:ui`, Flame, components, widgets or `core` imports.

| Type | Responsibility |
| --- | --- |
| `WorldPoint` | Immutable world-space coordinate; value equality. |
| `WorldBounds` | Validated rectangle (finite edges, positive extents), `centered()`, `contains()`. |
| `WorldSolidArea` | Validated axis-aligned solid (finite, positive size); value equality for duplicate detection. |
| `WorldDefinition` | `id`, `bounds`, `spawnPoint`, unmodifiable `solidAreas`; validates identity, spawn-inside-bounds and exact duplicate solids. Overlapping solids are allowed. |
| `PlayerSpawnValidator` | Validates a concrete collision-body rectangle (plain doubles) against bounds and solids; no dependency on `PlayerComponent`. |
| `development_world_definition.dart` | In-code development fixture, engine default and JSON equivalence reference. |

Dependency direction: `lib/game → lib/features/exploration/domain` is allowed.
`lib/game/world/world_geometry.dart` adapts the definition to engine types
(`toGameWorldBounds`, `toSolidObstacleRects`); `lib/game/world/world_bounds.dart`
is the engine-space rectangle derived only through that adapter.

### Spawn semantics

- `WorldDefinition.spawnPoint` is the player component position (visual center).
- The player collision body is 18 x 12 centered `(0, 15)` from that position.
- `PlayerComponent` requires an explicit `position`; there is no implicit
  `(0, 0)` default. `EchoesGame` passes the definition's spawn.
- Validation runs on the body the simulation will use, not on the requested
  doubles: `EchoesGame.onLoad` builds the `Vector2` and the component, reads
  `player.collisionBody` (Float32-backed from the stored position) and validates
  those four edges.
- Nothing is added to the world until the body passes: no background, grid,
  obstacle, joystick or player. The player is created but not mounted.
- The validator rejects a body that overlaps a solid or extends outside the
  bounds; touching an edge is allowed; invalid spawns are never relocated.
- Definition invariants throw `ArgumentError` at construction, so an invalid
  definition cannot reach the engine.

### Float32 spawn precision correction

Review reproduced a blocking defect: validating double spawn values while
`PlayerComponent.position` is Float32-backed let a spawn accepted as "exactly
touching" be stored slightly penetrating, and `PlayerCollisionResolver` does not
depenetrate. Validation now uses the stored body edges, so a body that only
penetrates after Float32 conversion is rejected (covered by
`test/widget/world_definition_game_test.dart`).

## Phase 2E world content pipeline

- JSON schema v1 fixture plus a pure-Dart codec with path-specific
  `ContentFailure`s, using full dotted paths such as `$.requirements.portraits`
  and `$.bodyAnimations[0].state`.
- `AssetTextSource` / `RootBundleAssetTextSource` keep asset access out of
  parsing; `AssetWorldDefinitionRepository` implements the domain
  `WorldDefinitionRepository` contract.
- `lib/app/providers/game_providers.dart`: `worldDefinitionRepositoryProvider`
  binds the asset repository, `worldDefinitionProvider` is a `FutureProvider`
  (auto-retry disabled) that loads the definition asynchronously.
- `GameScreen` is a `ConsumerWidget` that watches `worldDefinitionProvider`:
  `LOADING WORLD` while loading, `WORLD CONTENT FAILED TO LOAD` with the failure
  message on failure; neither state constructs a game. On success it builds
  `_WorldGameView` (keyed by world id), which creates exactly one `EchoesGame`.
- A same-ID refresh is still unsupported: a new definition instance with the same
  ID keeps the mounted engine until a reload feature is approved.

## Current architecture: character animation pipeline

**Loader contract** — `lib/game/characters/character_animation_resources_loader.dart`:

```dart
abstract interface class CharacterAnimationResourcesLoader {
  Future<CharacterAnimationResources> loadProtagonist();
}
```

Contract: the caller owns the returned `CharacterAnimationResources`; the loader
disposes anything it created when loading fails; the loader never caches, so each
call returns a fresh, independently owned aggregate.

**Composition-layer implementation** —
`lib/app/loaders/asset_character_animation_resources_loader.dart`. It lives in
`lib/app` because it composes `lib/data` adapters (`AssetCharacterAnimationRepository`,
`AssetCharacterImageRepository`, `RootBundleAssetTextSource`,
`RootBundleAssetByteSource`, `FlutterImageDecoder`) with `lib/game` types, which
neither layer may do alone. It fronts the fixed character id `protagonist`;
both repositories are optionally injectable for tests. Its try/catch around the
`CharacterAnimationResources` constructor is defensive only (the constructor
cannot throw today) so that images are never orphaned if that changes.

**Provider** — `characterAnimationResourcesLoaderProvider` in
`lib/app/providers/game_providers.dart` is a plain `Provider`
(not a `FutureProvider`) precisely because the loader caches nothing.

**Ownership by stage** (`lib/ui/screens/game_screen.dart`,
`_WorldGameViewState._loadResources`):

| Stage | Owner | Release path |
| --- | --- | --- |
| `loadProtagonist()` in flight | none yet | — |
| Result returned, before the `EchoesGame(...)` call | the screen state | `resources.dispose()` |
| After `EchoesGame(...)` construction | `EchoesGame` | `game.disposeProtagonistResources()` only |

- Screen-side releases: the `!mounted` branch after loading, and the inner
  catch around construction (ownership had not moved).
- Engine-side releases: `EchoesGame.onLoad` failure and `onRemove` both call
  `disposeProtagonistResources()`, which is idempotent and nulls the reference.
- The screen keeps `_game` and calls `disposeProtagonistResources()` in its own
  `dispose()` as the safety net for a game that never reached a `GameWidget`.
  In the normal path the `GameWidget` child is already disposed by then
  (children unmount before parents; Flame 1.35.1 `game_widget.dart:305-307`), so
  the call is a no-op. The screen never disposes a transferred aggregate itself.
- A protagonist load failure shows the existing world-error view; there is no
  placeholder fallback.

**Player wiring:** `EchoesGame` accepts optional `protagonistResources` and
passes them to `PlayerComponent`, which requests `bodyAnimation(walk, facing:)`
while moving and `bodyAnimation(idle, facing:)` while standing, where the facing
is the player's last facing direction (`_facing`), then renders the ticker's
current frame. `FlameCharacterAnimationAdapter` remains a stateless, non-owning
factory; `CharacterAnimationResources.dispose()` is the single disposal entry
point and is idempotent.

### Phase 3A.6 — Protagonist directional idle

Standing still now shows the facing-specific idle instead of the shared combat idle.
No domain, codec, schema, repository or provider change was needed: the pipeline
already models an optional `facing` per body animation (Turin has shipped a
directional idle since Phase 3A.3.1).

**Manifest** — `assets/game_data/characters/protagonist.json`:

- The `idle` requirement now demands all four facings:
  `{ "state": "idle", "facings": ["down", "left", "right", "up"] }`. A missing or
  renamed directional idle therefore fails at load time instead of degrading at
  runtime, so the player needs no fallback lookup.
- Four body animations were added, mirroring Turin's structure: `idle_down`,
  `idle_left`, `idle_right`, `idle_up` — each `state: "idle"`, an explicit
  `facing`, atlas
  `assets/images/characters/protagonist/animations/body/idle/idle_<facing>.json`,
  one frame (`idle_<facing>.ase`) and `loop: true`.
- The pre-existing non-directional `idle` entry (6 frames, `idle.json`) is kept
  unchanged and deliberately not deleted; nothing requests it today.

**Runtime** — `lib/game/components/player_component.dart`:

- The animation key is now `walk/<facing>` or `idle/<facing>`, and the idle branch
  calls `bodyAnimation(BodyAnimationState.idle, facing: facing)` using the existing
  `_facing` field. No new facing state, no abstraction, no fallback.
- `_facing` already survived stationary frames before this phase; the only change is
  that the idle selection now reads it. Walking selection, movement maths, joystick
  and input are untouched.
- Spawn behaviour: `_facing` starts as `down`, so the first standing frame is
  `idle/down` before any input.
- Because the key includes the facing, a new facing after movement re-selects the
  matching idle and recreates the ticker; a 1-frame animation makes this invisible.

**Tests** — `test/unit/player_animation_test.dart`,
`test/unit/character_animation_real_assets_test.dart`,
`test/unit/character_flame_animation_real_assets_test.dart`,
`test/unit/character_image_real_assets_test.dart` (details in "Test baseline").

**Files changed in Phase 3A.6** (all uncommitted):

| File | Purpose |
| --- | --- |
| `assets/game_data/characters/protagonist.json` | Four facing-specific idle entries; `facings` added to the idle requirement; original `idle` entry kept. |
| `lib/game/components/player_component.dart` | Idle key and request follow `_facing`; doc comment updated. |
| `test/unit/player_animation_test.dart` | Directional idle coverage (spawn, all four stops, facing change, single frame). |
| `test/unit/character_animation_real_assets_test.dart` | New protagonist counts, directional idle metadata checks, requirement test. |
| `test/unit/character_flame_animation_real_assets_test.dart` | Body-animation count assertion 6 -> 10 (the test already builds every entry). |
| `test/unit/character_image_real_assets_test.dart` | Image count assertion 6 -> 10. |
| `docs/development/SESSION_HANDOFF.md` | This documentation. |

**Known limitations of this integration:**

- Standing does not animate. That is the approved artwork, not a defect; do not
  add frames or switch back to the combat idle without a new decision.
- The non-directional `idle` entry now exists only as preserved content. If it is
  ever removed, `idle.json`/`idle.png` become unreferenced staged art and must be
  added to the list in "Known risks".
- There is no runtime fallback. A character that lacks the requested facing gets
  `null` from `bodyAnimation` and keeps its previous frame; the protagonist cannot
  reach that state because its idle requirement enforces all four facings.

## Phase 3B.1 — Turin companion trailing follow

Turin now loads through the generalized character resource pipeline and renders as a
following companion.

**Loader** — `CharacterAnimationResourcesLoader` now exposes `loadCharacter(String characterId)`;
the concrete loader fronts no single character. Protagonist and Turin use the same path.

**Component** — new `lib/game/components/turin_component.dart`: receives pre-loaded resources,
renders at native 64×64 with center anchor, selects `walk/<facing>` while moving and
`idle/<facing>` while stationary based on its own movement, no procedural fallback.

**Follow** — `lib/game/movement/companion_follow.dart` computes a target [distance] behind the
protagonist along its last facing and applies frame-rate-independent exponential smoothing
with a stopping distance to avoid jitter. Initial spawn snaps Turin to the target.

**Integration** — `EchoesGame` accepts optional `turinResources`, creates the `TurinComponent`
in `onLoad` (reusing the shared collision resolver), and disposes Turin resources idempotently.
`GameScreen._loadResources` loads protagonist then Turin; failure of either fails the whole
load and disposes already-loaded resources.

**Collision** — Turin reuses the existing `PlayerCollisionResolver` (world bounds + solids) for
its smoothed steps; no Turin–protagonist collision. Body size 32×12 with a (0, 26) offset so the
body sits at the sprite's feet (bottom of the 64×64 canvas), consistent with the protagonist's
feet-based collision body. Each step is resolved, so solid penetration and out-of-bounds
movement are prevented; the remaining limitation is that Turin can become stuck or idle against
an obstacle because no pathfinding is implemented.

**Render size** — native 64×64 (no scaling), center anchor, consistent with the protagonist's
convention; preserves Turin's intended proportions.

**Tests** — 280 total (was 265); added loader Turin/unknown-id coverage, `CompanionFollow`
unit tests, Turin presence/initial-idle, feet-alignment, animation-switching, blocked-movement,
stopping-distance, facing-preservation, noise-immunity, and catch-up widget tests; updated
GameScreen widget tests for two-resource loading.

**Limitations** — no visual/runtime check performed (unit/widget tests only); follow is simple
trailing (no pathfinding), so Turin can become stuck or idle when an obstacle blocks his direct
trailing path; no Turin reactions/portraits or dialogue.

### 3B.1.1 correction (same phase, no new phase)

- Feet-based collision geometry: 32×12 body at (0, 26) offset, feet at the bottom of the 64×64
canvas; render anchor remains center for coordinate consistency with the protagonist.
- Added Turin animation-switching and feet-alignment tests (`test/widget/turin_component_test.dart`).
- Corrected obstacle limitation wording: steps are resolved (no penetration); the limitation is
stuck/idle against obstacles, not cutting through geometry.

### 3B.1.3 correction (same phase, no new phase)

- Responsive virtual joystick sizing: scale factor from viewport dimensions
  (reference 800×600), clamped to [0.8, 1.6]; base radius 56, knob 22, input
  knobRadius 34, margins 32/28 scale together. Position recalculates on resize.
- Added 8 responsive joystick tests (phone, tablet, max clamp, min clamp,
  proportionality, boundaries, dynamic resize, input drag gesture).
- Test count 288.
- Polish pass (Phase 3B.1.3-polish): typed `CircleComponent` assertions replace
  `as dynamic` casts; full bounding-box bounds at phone (800x600) and tablet
  (1280x960) viewports; dynamic resize recalculation; real pointer-drag gesture
  exercising `relativeDelta` and reset on release.
- `GameScreen` does **not** wrap `GameWidget` in a `SafeArea`: `GameWidget` sits
  in `Positioned.fill` inside a `Stack`; `SafeArea` is applied only to the back
  button and status indicator overlays.

### 3B.1.4 correction (same phase, no new phase)

- Restored translucent dark background paint `Color(0x66101820)` and translucent
  light knob paint `Color(0xCCE6E2D3)` in `VirtualJoystick`.
- `_applyScale` now updates both `radius` and `size` (`Vector2.all(radius * 2)`)
  for `background` and `knob`, and keeps `knobRadius` strictly smaller than
  `background.radius` (34*s + 22*s <= 56*s) so the knob travels inside the outer
  circle.
- Added size/paint/travel consistency assertions to
  `test/widget/virtual_joystick_test.dart`. Test count 293.
- Validation: format exit 0, analyze 0 issues, tests 293 passed, debug APK built.

### 3B.1.2 correction (same phase, no new phase)

- Root cause: animation state used an exact-zero check (`Vector2.isZero()`) on the resolver
  output. Float32 clearance snaps and tiny resolved displacements (≈1e-4) kept Turin in his
  walking animation even when he was effectively stopped.
- Fix: classify movement using a 1e-3 world-unit threshold; only apply displacement and mark
  moving when the resolved step exceeds it. Idle preserves the last facing.
- Added regression tests for blocked movement, stopping distance, facing preservation, noise
  immunity, and walking while catching up. Test count 280.

### Phase 4A.1 — Interactive triggers and data-driven dialogue foundation (`77e6d60`)

- Added a second explicit boundary channel: `GameCommandBus` plus sealed
  `GameCommand` in `lib/core/commands/`. `gameCommandBusProvider` is
  application-scoped and disposes with the provider scope.
- Added `InteractionAvailable` / `InteractionUnavailable` game events carrying
  trigger ID, dialogue ID, and prompt label; no Flame component is exposed.
- Exploration domain now has `WorldInteractionZone` (validated ID, bounds,
  dialogue ID, prompt label) and deterministic first-match
  `InteractionZoneLocator`. `WorldDefinition` accepts optional
  `interactionZones` (default empty), exposes an unmodifiable list, and rejects
  duplicate zone IDs.
- Schema v1 world codec parses optional `interactionZones` with nested
  `bounds: {left, top, width, height}` and dotted `ContentFailure` paths.
  Documents without the field still parse unchanged.
- Added pure dialogue domain (`DialogueSequence`, `DialogueRepository`), a
  schema v1 `DialogueSequenceJsonCodec`, and `AssetDialogueRepository` loading
  `assets/game_data/dialogues/<id>.json`.
- Added `pathmere_welcome_sign` dialogue and a matching interaction zone just
  south of the Pathmere welcome-sign solid (`left: 505, top: -106, width: 234,
  height: 86`), so the zone is walkable and does not overlap the sign.
- `EchoesGame` accepts an optional `GameCommandBus`, gates the existing player
  input closure (`_movementEnabled ? joystick.relativeDelta : Vector2.zero()`),
  and updates `InteractionProximityTracker` from the player's collision-body
  center. Interaction events fire only on entry/exit transitions.
  `PlayerComponent` and `VirtualJoystick` are unchanged.
- `DialogueController` (`AsyncNotifier`) loads first, pauses movement only after
  a successful load, advances lines, and resumes movement on close. Closing
  during a load cancels the late result; load failures do not pause movement.
- `GameScreen` renders a landscape-friendly `SafeArea` Interact button and
  mounts `DialogueOverlay` (speaker, current line, progress, Next/Close). Screen
  disposal schedules dialogue cleanup after unmount, avoiding provider
  modification during widget teardown.
- Validation: format exit 0, analyze 0 issues, 332 tests passed, debug APK
  built.

### Phase 4B.1 — Overworld HUD and inventory shell (`4210913`)

- `MovementGate` (`lib/core/commands/movement_gate.dart`) is now the single
  movement-pause coordinator. Each overlay pauses with its own owner token and
  the engine receives `SetPlayerMovementEnabled` only on the 0 -> 1 and 1 -> 0
  transitions, so closing one overlay can never resume movement another still
  holds. `movementGateProvider` binds it to `gameCommandBusProvider`, and
  `DialogueController` pauses/resumes through the gate (`this` as owner) instead
  of sending the command directly.
- `WorldDefinition` gained optional `displayName` and `objectiveLabel`
  (optional, blank rejected). The schema v1 codec parses them
  backward-compatibly: absent fields stay `null`, present labels are trimmed,
  and failures report `$.displayName` / `$.objectiveLabel` with `invalid_type`
  or `invalid_value`. Pathmere is authored as `Pathmere` /
  `Explore the village`; no schema bump was needed.
- New pure-Dart inventory feature: `domain/item_effect.dart` (sealed
  `ItemEffect`, `RestoreHealthEffect`), `domain/inventory_item.dart`,
  `domain/inventory_stack.dart`, and `application/inventory_controller.dart`
  (`InventoryState` with `stacks`, `selectedItemId`, `isOpen`, `selected`,
  `isEmpty`, `canUseSelected`; `InventoryController` with `open`, `close`,
  `add`, `select`, `consumeSelected`). The bag starts genuinely empty: nothing
  seeds items, and nothing applies a consumed effect yet (that belongs to the
  future health/combat system).
- `OverworldHudOverlay` renders the `Region — Objective` pill plus an Inventory
  button in the top-right `SafeArea`; `InventoryOverlay` renders a modal scrim
  and panel with either the empty state or the stack list, selected item details,
  a Use button disabled unless the selection has an effect, and Close. Both
  reuse the dialogue panel's `deepSlate`/`ember`/`parchment` language.
- `GameScreen` hides the HUD and the Interact button while the inventory is open,
  mounts the inventory only when no dialogue is visible (and vice versa), and
  schedules `close()` by microtask on unmount so movement cannot stay paused.
- No changes to `PlayerComponent`, `TurinComponent`, `VirtualJoystick`,
  `EchoesGame`, or any asset loader. No item JSON loader, NPCs, quest tracking or
  combat were added.
- Validation: `dart format --output=none --set-exit-if-changed lib test` 0
  changed (143 files), `flutter analyze` 0 issues, `flutter test` 373 passed,
  `flutter build apk --debug` succeeded.

### Phase 5A.1 — Local save persistence foundation (`28f81a5`)

- Dependencies: `drift ^2.35.4`, `path_provider ^2.1.6`, `path ^1.9.1`. No
  `sqlite3_flutter_libs` (sqlite3 3.x bundles SQLite through build hooks) and no
  `drift_dev`/`build_runner`: the single table is hand-written SQL, and
  `NativeDatabase.memory()` was verified working under `flutter test` on this
  host before any schema code was written.
- Pure domain: `features/save/domain/` (`GameSaveSnapshot`, `SaveItemEntry`,
  `SaveRepository`) plus `features/inventory/domain/item_catalog.dart`. No
  Flutter, Flame, `dart:ui`, `core` or drift imports.
- Persistence: `SaveDatabase` takes an injected `QueryExecutor` and opens a
  `LazyDatabase` over `getApplicationDocumentsDirectory()` in production. It
  creates `save_slots (slot_id TEXT PRIMARY KEY, region_id, player_x, player_y,
  items_json, schema_version, updated_at_utc)` with `customStatement`.
  `DriftSaveRepository` uses parameterised SQL and maps SQLite errors, corrupt
  item JSON and schema mismatch to `StorageFailure` codes `save_read_failed`,
  `save_write_failed`, `save_version_mismatch`, `save_corrupt`.
- Engine: `EchoesGame` accepts `initialPlayerPosition`, validates it with the
  existing `PlayerSpawnValidator`, and falls back to the authored spawn when a
  restored position is blocked. It emits `PlayerPositionChanged` once on load,
  at most every 0.25 s while moving at least one world unit, and immediately
  when movement is paused. `PlayerComponent` and `TurinComponent` are unchanged.
- Application: `SaveController` (`saveNow`, `prepareContinue`, `startNewGame`)
  writes region id, position, and item ids/quantities into the single `primary`
  slot; `playerPositionProvider` mirrors engine events,
  `pendingRestoreProvider` carries a restore into the next session, and
  `hasSaveProvider` backs the home screen. `InventoryController.replaceAll`
  swaps the bag when restoring.
- UI: `InventoryOverlay` gains SAVE with `SAVED` / error feedback;
  `HomeScreen` shows **CONTINUE** above an outlined **ENTER PATHMERE** when a
  save exists, and a new game deletes the slot; `GameScreen` forwards position
  events and applies a pending restore once, resolving item ids through
  `ItemCatalog` (empty until item content is authored, so unknown ids are
  skipped).
- Validation: format 157 files / 0 changed, analyze 0 issues, 412 tests passed,
  debug APK built.

Phase 5A.2 then synchronised `phaseLabel` and the four architecture
documents with this codebase; it changed documentation only.

### Phase 6A.1 — Quest & Objective Progression Foundation (uncommitted)

- Pure quest domain in `lib/features/quests/domain/` (`QuestStatus`, `QuestStep`,
  `QuestDefinition`, `QuestProgress`, `QuestRepository`) with zero cross-feature
  domain imports; pure save-domain `SaveQuestEntry`.
- Quest content codec (`lib/data/serialization/quest_definition_json_codec.dart`,
  schema v1) plus `AssetQuestRepository` loading
  `assets/game_data/quests/pathmere_chapter_1.json` (registered in `pubspec.yaml`).
- `QuestController` (`Notifier<QuestState>`) loads definitions, applies restored
  progress, auto-activates `pathmere_chapter_1` on world load until NPC
  quest-givers exist, records objectives idempotently, and resets for new games.
- `DialogueSequence` gained optional paired `questId`/`questStepId`; codec parses
  them backward-compatibly; `pathmere_welcome_sign.json` carries the trigger;
  `DialogueController.advance()` fires `recordObjective` only when advancing past
  the final line (not on `close()`).
- `OverworldHudOverlay` prefers `activeObjectiveLabel`, falling back to
  `WorldDefinition.objectiveLabel`; `GameScreen` initializes quests from loaded
  definitions plus restored entries and passes the active label to the HUD.
- Save schema bumped to v2: `quests_json TEXT NOT NULL DEFAULT '[]'`, `onUpgrade`
  migrates v1 rows with `quests_json = '[]'`; `GameSaveSnapshot` and
  `SaveQuestEntry` persist/restore quest progress; `SaveController` includes
  quest progress in `saveNow()`, forwards restored quests, and resets quests in
  `startNewGame()`.
- Providers wired: `questRepositoryProvider`, `questDefinitionsProvider`,
  `questControllerProvider`.
- Tests: new quest domain/codec/repository/controller tests plus extensions to
  dialogue, snapshot, drift (v1->v2 migration and corrupt quests), save
  controller, HUD, and GameScreen restore tests. `pathmere_chapter_1` starts
  active on world load until NPC quest-givers exist.
- Validation: format 0 changed, analyze 0 issues, 455 tests passed, debug APK
  built.

### Phase 6B.1a — Aster & Nia NPC placement, idle animations, and collision (uncommitted)

- Registered `assets/images/characters/aster/animation/idle/` and
  `assets/images/characters/nia/animation/idle/` in `pubspec.yaml`; walk and
  dialogue-sprite folders remain unregistered until their atlases are usable.
- Added schema-v1 manifests `assets/game_data/characters/aster.json` and
  `nia.json`, each declaring four directional `idle` animations backed by the
  existing single-frame atlases with empty reactions and portraits.
- Added pure-Dart `WorldNpcFacing` and `WorldNpcPlacement` to
  `lib/features/exploration/domain/`; placements validate trimmed ids, finite
  positions and a positive finite `displayHeight`, and compare by value.
- `WorldDefinition` gained optional `npcPlacements` (unmodifiable, unique ids,
  positions inside bounds); `WorldDefinitionJsonCodec` parses optional root
  `npcs` backward-compatibly with path-specific failures such as
  `$.npcs[0].facing` and duplicate ids at `$.npcs`.
- `pathmere_village_1.json` now places Aster at `(-150, -52)` and Nia at
  `(150, -41)`, both facing down with display heights 64 and 42, plus two
  `20x10` feet solids at `y = -25..-15`. The road-centre corridor and existing
  welcome-sign assertions are unchanged; no Aster/Nia interaction zones or
  dialogue files were added.
- Added `NpcComponent`, which renders the requested directional idle, derives a
  stable scale from the canonical `idle/down` frame height, uses priority 8 and
  throws when the required idle animation is missing. It owns no resources.
- `EchoesGame` accepts `npcResources`, spawns one NPC per placement, fails with
  a clear `StateError` when a character resource is missing, and exposes
  idempotent `disposeNpcResources()` on load failure and `onRemove`.
- `GameScreen` loads each unique NPC `characterId` once, disposes partial loads
  on failure, passes the resource map to the engine, and disposes it on unmount
  and construction failure.
- Tests: new placement, codec/domain, NPC component, Pathmere real-asset and
  GameScreen NPC lifecycle tests; `echoes_game_test.dart` covers spawning,
  missing-resource failure and disposal.
- Validation: format 178 files / 0 changed, analyze 0 issues, 478 tests passed,
  debug APK built.

### Phase 6B.1b — Chapter 1 story brief and Aster/Nia dialogue/quest wiring (`9691bed`)

- Added `docs/design/chapter_1_story_brief.md`, recording the canonical Chapter
  1 brief: audience, genre, premise, four regions, Pathmere's corrupted
  navigation network, Turin/Aster/Nia, the Chapter 1 event sequence, and the
  Fight/Items/Mercy combat overview.
- Expanded `pathmere_chapter_1` to three sequential steps:
  `read_welcome_sign` (`Explore the village`), `talk_to_aster` (`Speak with
  Aster`) and `talk_to_nia` (`Speak with Nia`). Schema version and display name
  are unchanged.
- Added `aster_intro.json` and `nia_intro.json`, each with three age-appropriate
  lines and the matching `pathmere_chapter_1` quest trigger. Aster explains the
  corrupted navigation network and his doubted methods; Nia greets the newcomer,
  explains she lives with Aster and organises his workshop, and asks for help.
- Added `aster_talk` and `nia_talk` proximity zones in
  `pathmere_village_1.json`, positioned in front of their feet solids with
  `promptLabel: "Talk"` and zero solid overlap. Existing welcome-sign and
  road-corridor assertions remain valid.
- Fixed the dialogue overlay's final-line action to call `advance()` rather than
  `close()`. The previous wiring closed the conversation without recording the
  linked quest step, so quest-giver dialogue could never advance objectives.
  Early/error close still uses `close()` and does not advance quests.
- Tests: extended Pathmere world/quest tests, added real-asset dialogue tests
  through `AssetDialogueRepository`, and added a widget test that enters
  `aster_talk`, sees the `Talk` prompt, completes `aster_intro`, and observes
  the HUD change to `Pathmere — Speak with Nia`.
- Validation: format 180 files / 0 changed, analyze 0 issues, 482 tests passed,
  debug APK built.

### Phase 6B.2 — Documentation and phase-label sync (uncommitted)

- `AppConstants.phaseLabel` now reads
  `Phase 6B · Quests & Pathmere NPCs`; `app_boot_test.dart` continues to assert
  the constant rather than a hardcoded milestone.
- `README.md` status, stack table and current-phase section now describe the
  multi-step `pathmere_chapter_1` flow, dialogue-driven HUD objectives, Drift
  save schema v2 with `quests_json`, declarative Aster/Nia placements and the
  archived Chapter 1 story brief. Combat/dodge-box, puzzles, item catalog
  content, audio and cloud sync remain listed as unimplemented.
- `docs/architecture/overview.md` records the quest feature and providers,
  `AssetQuestRepository`/`QuestDefinitionJsonCodec`, save schema v2 and the
  `quests_json` migration, `NpcComponent` and declarative `WorldNpcPlacement`,
  and `OverworldHudOverlay.activeObjectiveLabel`.
- `docs/architecture/project_structure.md` now matches ground truth: populated
  `quests` feature and assets, Aster/Nia manifests and idle folders, quest
  repository/codec, `NpcComponent`, `save_quest_entry.dart`, the design brief,
  and the 482-test / 180-file baseline.
- Validation: format 180 files / 0 changed, analyze 0 issues, 482 tests passed,
  debug APK built.

### Phase 7A.1 — Combat and dodge-box foundation (uncommitted)

- Added a pure-Dart combat domain under `lib/features/combat/domain/` with no
  Flutter, Flame, `dart:ui` or `core` imports: immutable `PlayerCombatStats` /
  `EnemyCombatStats`, `CombatPhase`, `CombatSkillDefinition`,
  `AttackPatternDefinition`, `EnemyDefinition`, sealed `CombatAction`,
  `CombatState`, the deterministic `CombatEngine`, `DodgeSimulation`, and the
  `debugCorruptedNodeEncounter` fixture.
- `CombatEngine` resolves FIGHT, stamina-costing SKILL, ITEM healing and MERCY;
  non-terminal actions select an attack pattern by turn and enter `enemyDodge`,
  while a zero-HP enemy, full Spare bar or defeated player terminates the
  encounter. Actions throw outside `playerTurn`; dodge outcomes throw outside
  `enemyDodge`.
- `DodgeSimulation` is the standalone dodge-box model: normalized analog
  movement, strict box clamping, authored projectile spawns, circle collisions
  with i-frames, hit counting, and a finite duration. It has no rendering or
  turn-state dependency.
- Added `DodgeCompleted` to the game event contract and a
  `CombatController extends Notifier<CombatState?>` in
  `lib/features/combat/application/`. The controller starts encounters, routes
  player actions, consumes `RestoreHealthEffect` items through
  `InventoryController`, completes dodge runs, and clears the battle. It is
  registered as `combatControllerProvider`.
- Added `lib/game/combat/`: `DodgeBoxComponent`, `SoulComponent` (blinks during
  i-frames), `ProjectileComponent`, and `DodgeArenaGame`. The arena owns frame
  timing and rendering only; it steps the simulation from the shared
  `VirtualJoystick`, syncs the components, and emits a single `DodgeCompleted`
  through a battle-scoped `GameEventBus`.
- Added `AppRoutes.battle` / `battleName`, registered `BattleScreen` in the
  app router, and implemented `BattleHud` + `BattleScreen`. The screen pauses the
  overworld through `MovementGate.pause(this)` while mounted, resumes in
  `dispose`, starts the debug encounter if none is loaded, hosts the Flame arena
  during `enemyDodge`, and listens for `DodgeCompleted` to apply the result.
  `BattleHud` shows enemy/player HP, Stamina and Spare bars, FIGHT/SKILL/ITEMS/
  MERCY controls during the player turn, terminal VICTORY/SPARED/DEFEATED
  banners, and `battle-return-button`.
- Added a `kDebugMode`-only **TEST BATTLE** button to `GameScreen` with
  `Key('debug-battle-button')`; it starts `debugCorruptedNodeEncounter` and
  pushes `/battle` so Pathmere stays mounted underneath.
- ITEMS consumes the selected inventory stack; SKILL offers the encounter's
  skills in a popup menu. The debug fixture is an in-code `Corrupted Node`
  (24 HP, 100 Spare threshold, 50 mercy gain, two dodge patterns, and a
  8-Stamina/8-damage Logic Pulse).
- Tests added: `combatant_stats_test.dart`, `combat_engine_test.dart`,
  `dodge_simulation_test.dart`, `combat_controller_test.dart`,
  `dodge_arena_game_test.dart`, `battle_screen_test.dart` and
  `game_screen_battle_trigger_test.dart` (30 new tests, 482 -> 512).
- Validation: format 204 files / 0 changed, analyze 0 issues, 512 tests passed,
  debug APK built.
- Deliberate limitations: no combat JSON codecs or Drift combat columns yet, no
  Chapter 1 boss, and the debug `Corrupted Node` is the only encounter. The
  arena/HUD were exercised by widget tests, not by a manual device playthrough.
  `EchoesGame`, `PlayerComponent`, `TurinComponent`, `NpcComponent` and
  `VirtualJoystick` were not modified.

### Phase 8A.1 — Pathmere Village_2 and region-aware save/continue (uncommitted)

- **Dependency blocker cleared:** `pubspec.yaml` now requests
  `audioplayers: ^6.1.0` and `video_player: ^2.9.2` instead of the merged
  `^6.8.1` / `^2.14.1`, which require Flutter >= 3.44 while this host runs
  3.38.5, so `flutter pub get` could not resolve at all. Resolution now succeeds
  and the merged audio/video code compiles.
- **Merge damage repaired:** `test/unit/pathmere_world_definition_test.dart`
  used `WorldInteractionZone`, `WorldNpcFacing` and
  `RootBundleAssetTextSource` without importing them; the three imports are
  back. `test/widget/home_screen_continue_test.dart` no longer violates
  `directives_ordering`.
- **One region catalog:** `WorldDefinitionRepository.loadWorldDefinition` now
  takes a `regionId`. `AssetWorldDefinitionRepository` resolves
  `pathmereRegionAssetPaths` (`pathmere_village_1`, `pathmere_village_2`) and
  throws `ContentFailure` codes `unknown_region` and `region_id_mismatch`.
  `AssetSceneLoader` reuses that catalog (`pathmereSceneAssetPaths` deleted), so
  a transition and a fresh start resolve regions through one list.
- `AppConstants.initialRegionId = 'pathmere_village_1'`;
  `worldDefinitionProvider` is a `FutureProvider.family` keyed by region id.
  `initialRegionIdProvider` captures the session's start region once, because
  the screen clears the pending restore as soon as it starts restoring; it
  lives in `save_controller.dart` beside that snapshot to avoid a provider-file
  import cycle. `currentRegionIdProvider` mirrors the engine's live region.
- **`RegionChanged`** joined the event contract (value equality). `EchoesGame`
  emits it after a successful `onLoad` and after every `_applyPendingScene()`.
  `SaveController.saveNow()` writes
  `currentRegionIdProvider ?? AppConstants.initialRegionId`, so a save made in
  Village_2 records `pathmere_village_2`; `startNewGame()` clears the live
  region and re-reads the start region.
- **Scene swaps now carry world content.** `_spawnNpcs()` (shared by `onLoad`
  and `_applyPendingScene`) spawns the destination's `npcPlacements`, `_npcs`
  are removed with the old world, and `_rebuildInteractionTracker()` rebuilds
  the proximity tracker from the new region's zones, emitting
  `InteractionUnavailable` for a zone the player was standing in. Before this, a
  transition kept Village_1's zones live and delivered an NPC-less Village_2.
- `GameScreen` watches `worldDefinitionProvider(initialRegionIdProvider)` and,
  when the definition belongs to the region catalog, preloads
  `pathmereNpcCharacterIds` (Aster, Nia) on top of the starting region's own
  placements, so arriving in Village_2 never hits the engine's
  missing-resource `StateError`. Probe worlds outside the catalog load exactly
  what they declare, which keeps the existing screen tests unchanged.
- **Content:** `pathmere_village_1.json` keeps its 24 solids and now has only the
  `pathmere_welcome_sign` zone; the orphaned `aster_talk` / `nia_talk` zones are
  gone (their NPCs and feet solids were already removed by the merge).
  `pathmere_village_2.json` keeps all 42 original solids, gains `displayName` /
  `objectiveLabel`, two 20x10 feet solids, `aster_talk` / `nia_talk` zones, and
  Aster at `(-110, -150)` / Nia at `(110, -150)`, both facing down in the
  navigation-station courtyard.
- **Tests:** repository region loading plus `unknown_region` /
  `region_id_mismatch`, region-keyed provider and start region, live-region
  saving and reset, Village_1 one-zone/no-NPC, Village_2 placements/feet/zones,
  Village_2 talk-zone reachability, a real-content round trip
  (Village_1 -> Village_2 -> Village_1 with `RegionChanged`, NPC spawning and
  `aster_talk`), and a `Continue` test restoring Village_2 with its NPCs and
  saved coordinates. 512 -> 551 tests.
- Validation: format 218 files / 0 changed, analyze 0 issues, 551 tests passed,
  debug APK built.
- Limitations: transitions were verified by widget tests driving the engine, not
  by a manual device playthrough. `BattleScreen`'s `/battle` route and the HUD
  region label still read the starting definition (`widget.definition`) rather
  than the engine's live region.

### Phase 10A.1 — Pure-Dart cloud backend service & AWS blueprint (uncommitted)

Adds an independent Dart backend package (`backend/`) and an AWS Terraform
blueprint (`infra/aws/`). No Flutter client `lib/` or `test/` files touched.

- `backend/`: `shelf` + `shelf_router` + `crypto` HTTP service with role modes
  (`api` / `worker` / `all`), in-memory repository abstractions (AuthStore,
  SaveArchiveStore, CommunityStore, ModerationQueueStore) with latest + previous
  save backup retention, PEGI-7 moderation filter, async ModerationWorker, JWT
  (HMAC-SHA256) auth with parental consent gate, cloud save checksum
  verification, community posts. Dockerfile (AOT) + docker-compose (api, worker,
  postgres, redis, minio).
- `infra/aws/`: Terraform VPC (10.0.0.0/16), ALB + WAF, ECS Fargate services,
  Multi-AZ RDS PostgreSQL, ElastiCache Redis, versioned S3, CloudFront.
- Validation: `cd backend && dart analyze` 0 issues; `dart test` 15 passed;
  `dart format` 0 changed. Root `flutter analyze` unchanged.

### Phase 9A.2 — AppConstants.phaseLabel and architecture doc sync (uncommitted)

Documentation and constant sync on top of the Phase 9A.1 commit. No gameplay,
engine, asset or test behaviour changed.

- `AppConstants.phaseLabel` updated from `Phase 8B · Combat, Regions &
  Interiors` to `Phase 9A · Overworld Enemy Encounters` (HomeScreen copy only;
  nothing branches on it). `app_boot_test.dart` passes unchanged.
- `docs/architecture/overview.md` now describes the implementation through
  Phase 9A.1: `WorldEnemyPlacement`/`WorldSize`, optional `"enemies"` parsing
  in `WorldDefinitionJsonCodec`, `encounterForEnemyId`, `OverworldEnemyComponent`,
  the `EnemyEncounterTriggered` event, the `ResolveOverworldEnemy` command, and
  `BattleScreen` returning terminal `CombatPhase` outcomes to `GameScreen`.
  Feature-module and command-table rows updated accordingly.
- Baseline confirmed: 613 passing tests across 231 formatted Dart files.
- Validation: `dart format --output=none --set-exit-if-changed lib test` 0
  changed, `flutter analyze` 0 issues, `flutter test` 613 passed,
  `flutter build apk --debug` succeeded.

### Phase 9A.1 — Overworld enemy encounters (`6a949bacb06ad1b5e42409fef94ca2bb0a45e4ff`)

Walking into the Corrupted Node in Pathmere Village 2 now launches
`BattleScreen` against Corrupted Node. Victory or a spare removes the node for
the session; defeat or escape re-arms it only after the player steps clear.

- **Placement:** `pathmere_village_2.json` gains an `enemies` array with one
  entry — `plaza_corrupted_node` at `(0, -100)`, enemy id `corrupted_node`,
  36x36 hitbox, display name `Corrupted Node`.
- **Domain:** new pure-Dart `WorldSize` and `WorldEnemyPlacement` (hitbox
  `Rect`/`Offset` from `dart:ui` per the placement contract, with a doc note),
  plus `WorldDefinition.enemyPlacements` (unmodifiable, duplicate-id and
  bounds/solid-overlap validation) and an optional `"enemies"` root field in
  `WorldDefinitionJsonCodec` (path `$.enemies[i]`).
- **Registry:** `encounterForEnemyId` in
  `lib/features/combat/domain/encounter_registry.dart` resolves `corrupted_node`
  to a fresh `CombatState` (encounter id `pathmere_corrupted_node`) built from
  the shared `pathmerePlayerStats`/`pathmereSkills` now exposed by
  `combat_fixtures.dart` (debug encounter behaviour unchanged);
  `CombatController.startEncounterById` drives it.
- **Engine:** `EchoesGame` keeps `_enemies`, `_defeatedPlacementIds`,
  `_engagedPlacementId` and `_rearmOnExitPlacementId`; `_spawnEnemies` mounts a
  procedural `OverworldEnemyComponent` (priority 6) per placement, and
  `_updateEnemyContact` emits `EnemyEncounterTriggered` on first overlap,
  suppressing repeats until the engagement resolves. `ResolveOverworldEnemy`
  removes a defeated placement and clears the session set, or re-arms an
  undefeated one only once the body leaves the footprint (no teleport, no
  re-trigger loop).
- **UI:** `GameScreen._onGameEvent` handles `EnemyEncounterTriggered` and
  `_startOverworldEncounter` starts the encounter, pushes `/battle`, then
  resolves the enemy from the popped `CombatPhase` (victory or spared =>
  defeated). `BattleScreen._returnToPathmere` now pops with the captured
  outcome instead of dropping it. A routerless mount (widget tests) resolves as
  not defeated instead of crashing.
- **Events/commands:** new `EnemyEncounterTriggered` event and
  `ResolveOverworldEnemy` command.
- **Tests (583 -> 613):** `world_enemy_placement_test.dart`,
  `encounter_registry_test.dart`, `pathmere_village_2_enemies_test.dart`,
  `echoes_game_enemy_test.dart`, `game_screen_encounter_test.dart`.
- **Validation:** `dart format` 0 changed (231 files), `flutter analyze` 0
  issues, `flutter test` 613 passed, `flutter build apk --debug` succeeded.
- **Limitations:** no enemy PNG (procedural component); no SQLite persistence;
  no JSON enemy catalog beyond the single placement.

### Phase 8B.3 — Live interior and region HUD labels (`540488a`)

Entering a shop now renames the overworld HUD pill. Before this, the pill always
read the starting definition, so standing in the bakery still said `Pathmere`.

- **`RegionChanged` carries labels.** The event keeps its positional `regionId`
  and adds optional `displayName` and `objectiveLabel` (both default `null`, and
  both included in `==`/`hashCode`), so existing `RegionChanged(id)` callers and
  assertions still compile and match.
- **The engine reports the destination's own labels.** A new private
  `EchoesGame._emitRegion()` sends `RegionChanged(_worldDefinition.id,
  displayName: …, objectiveLabel: …)` from `onLoad` and from
  `_applyPendingScene()`, so an edge transition and a door transition both report
  the world the player actually arrived in.
- **`GameScreen` mirrors them.** `_WorldGameViewState` keeps
  `_liveDisplayName`/`_liveObjectiveLabel`, updated on `RegionChanged`, and passes
  `_liveDisplayName ?? widget.definition.displayName` (same for the objective) to
  `OverworldHudOverlay`. `OverworldHudOverlay` itself is unchanged, and a quest's
  `activeObjectiveLabel` still wins over the authored objective.
- **Content:** the three interior worlds already declare `Pathmere Bakery`,
  `Pathmere Café` and `Sans's Shop`; `pathmere_interiors_test.dart` now asserts
  those strings directly. Neither the bakery nor the café authors an objective
  line, so the pill falls back to the quest objective there.
- **Tests:** `door_transition_test.dart` asserts the `displayName` sequence
  `Pathmere -> Pathmere Bakery -> Pathmere` with the matching objective labels;
  `game_screen_door_test.dart` asserts the rendered pill text changes from
  `Pathmere — Explore the village` to `Pathmere Bakery — Explore the village` on
  entry and back on exit.
- **Validation:** `dart format --output=none --set-exit-if-changed lib test` 0
  changed (222 files), `flutter analyze` 0 issues, `flutter test` 583 passed
  (582 + the new interior-name test), `flutter build apk --debug` succeeded.
- **Limitations:** the pill still prefers the active quest objective, so a quest
  in a shop would show the shop name with the quest line; `BattleScreen` and its
  `/battle` route still read their own definition, which is out of scope here.

### Phase 8B.2 — Documentation, phase label and handoff sync (`e8d2b39`)

Documentation-only phase: no gameplay, engine, asset or test behaviour changed.
The repository now describes what Phases 7A.1, 8A.1 and 8B.1 actually shipped.

- `AppConstants.phaseLabel` is `Phase 8B · Combat, Regions & Interiors`
  (`HomeScreen` copy only; nothing branches on it). `app_boot_test.dart`
  asserts the app shell, not the label, so it passes unchanged.
- `README.md` status block, technology table and "Current development phase"
  section now cover turn-based combat (FIGHT/SKILL/ITEMS/MERCY, the Flame
  dodge-box arena, `BattleScreen`/`BattleHud`, the `kDebugMode` **TEST BATTLE**
  trigger), the two connected Pathmere regions, the three enterable interiors
  with **Enter**/**Exit** door prompts, the dynamic map-sprite bounds and
  region-aware **CONTINUE**. The unimplemented list is now accurate: JSON
  enemy/ability catalogs, status effects, overworld encounters (the debug button
  is compiled out of release builds), puzzles, item catalog content and item
  effects outside combat healing, extra save slots/cloud sync, and audio beyond
  the opening soundtrack.
- `docs/architecture/overview.md` documents the `combat` feature module
  (`CombatEngine`, `DodgeSimulation`, `CombatController`), `lib/game/combat/`
  (`DodgeArenaGame` and its components), `BattleScreen`/`BattleHud` on
  `AppRoutes.battle`, a new "Scene transitions, doors and the region catalog"
  section (`SceneTransition`, `ActivateInteractionZone`, `RegionChanged`,
  `WorldInteractionZone.scene`, `pathmereRegionAssetPaths`), the
  `InteractionAvailable`/`DodgeCompleted` event payloads, `AssetSceneLoader` in
  the composition table, and the combat/region wiring in runtime composition.
- `docs/architecture/project_structure.md` matches the tree at `8d2c88d`:
  `assets/maps/interiors/` with its PNG/atlas/world triples, the `combat` feature
  (`domain` + `application`), `lib/game/scene/` and `lib/game/combat/`,
  `ui/screens/battle_screen.dart`, `ui/widgets/battle_hud.dart`, the nineteen
  registered asset folders, and the 62 unit / 29 widget file layout with the
  582-test, 222-file baseline. No `.gitkeep` file was removed.
- Baseline confirmed: `582` passing tests across `222` formatted Dart files.
- Validation: `dart format --output=none --set-exit-if-changed lib test` 0
  changed (222 files), `flutter analyze` 0 issues, `flutter test` 582 passed,
  `flutter build apk --debug` succeeded.

### Phase 8B.1 — Bakery, Café and Sans Shop interiors (`8d2c88d`)

Walking up to the Bakery, Café or Sans Shop door in Pathmere now shows an
**Enter** prompt; confirming it fades into a hand-authored interior with
full perimeter/furniture collision, and the interior's exit mat fades back to
the exact doorway facing down. Saving inside an interior and tapping
**CONTINUE** restores the player inside it, because `RegionChanged` already
drives `currentRegionIdProvider` and the region catalog resolves the region.

- **Registration:** `pubspec.yaml` registers `assets/maps/interiors/`, and
  `pathmereRegionAssetPaths` gains `pathmere_bakery`, `pathmere_cafe` and
  `pathmere_sans_shop` (`assets/maps/interiors/*_world.json`). The world files
  use the `_world` suffix because `bakery.json`/`cafe.json`/`sans.json` are
  LibreSprite atlas metadata and are not read at runtime.
- **Zone contract:** `WorldInteractionZone` keeps its dialogue constructor and
  adds `WorldInteractionZone.scene(...)` with `targetRegionId`,
  `targetEntryPoint` and an optional `facing` (default `down`). The class still
  lives in `lib/features/exploration/domain/` and is pure Dart;
  `isSceneTransition` states which kind it is and `dialogueId` is `null` for a
  scene zone. `facing` reuses `WorldNpcFacing` so the exploration domain gains
  no new enum and no character-feature import.
- **Codec (schema v1, no bump):** `dialogueId`, `targetRegionId`,
  `targetEntryPoint` and `targetFacing` are all optional in JSON, and every
  existing document still parses. The kinds are mutually exclusive: declaring
  both reports `ambiguous_zone_target`, declaring neither reports
  `missing_zone_target`, and a partial scene zone reports the usual
  `missing_field` on `$.interactionZones[i].targetRegionId` or
  `...targetEntryPoint.y`. An unknown `targetFacing` value reports
  `invalid_value` at `$.interactionZones[i].targetFacing`.
- **Event and command:** `InteractionAvailable.dialogueId` is now nullable and
  the event carries `targetRegionId` plus `isSceneTransition`, so the UI can
  tell a content prompt from a door. `ActivateInteractionZone(triggerId)` is
  the new command; `GameScreen` sends it for a scene zone and keeps opening the
  dialogue itself for a dialogue zone, so widgets still never touch components.
- **One transition path:** new `lib/game/scene/scene_transition.dart`
  (`targetWorldId`, `entryPoint`, `facing`). `_updateSceneExits()` builds one
  from a `SceneEdgeLink` (facing from the edge) and the new
  `_activateInteractionZone()` builds one from the authored zone (facing from
  the zone); both call `_beginSceneTransition(SceneTransition)`, so the fade,
  the black-frame swap, entrance validation, NPC respawn, tracker rebuild and
  `RegionChanged` are shared rather than duplicated. `_activeLink` became
  `_pendingTransition`. A dialogue zone's command is ignored by the engine, and
  a command arriving during a fade is ignored.
- **Dynamic map bounds:** `_mountWorldArt()` now sizes and positions the map
  sprite from `definition.bounds` instead of the hardcoded 1600x1200 at
  `(-800, -600)`, which was what let a 310x226 interior render at the wrong
  scale and offset. The development world and both villages are unaffected
  because their bounds already were 1600x1200.
- **Village content:** `pathmere_village_1.json` adds `bakery_door`
  `{-395, -166, 52x36}`, `cafe_door` `{59, -140, 64x34}` and `sans_shop_door`
  `{-572, -143, 64x36}`, each flush with its building's south face, clear of
  every solid (the bakery zone is 52 wide to clear the lamp post at
  `x -338..-309`), targeting the matching interior at the interior spawn with
  `targetFacing: up`. Doorways were measured from `Village_1.png`.
- **Interior content:** `bakery_world.json` (310x226, spawn `(0, 60)`,
  `bakery_exit` at `{-30, 62, 44x30}`), `cafe_world.json` (317x237, spawn
  `(70, 40)`, `cafe_exit` at `{34, 30, 46x32}`) and `sans_world.json` (455x236,
  spawn `(75, 45)`, `sans_shop_exit` at `{50, 55, 50x32}`). Each world covers
  the art's black margins with perimeter solids, blocks the counters, shelves,
  freezers, tables and seating with furniture solids, leaves the exit corridor
  open, and returns to the village doorway that enters it. Spawns put the body
  centre inside the exit zone, so the **Exit** prompt is offered on arrival.
- **Tests (551 -> 582):** scene-zone validation and XOR invariants
  (`world_interaction_zone_test`), door-zone parsing plus
  `ambiguous_zone_target` / `missing_zone_target` / invalid facing / partial
  entry point (`world_definition_interaction_zones_test`), catalog bounds and
  interior display names (`asset_world_definition_repository_test`), the new
  `pathmere_interiors_test` (bounds, spawn body, exit-zone/solid clearance,
  two-way village link, exit-entry clearance and body-BFS reachability),
  Village_1 door geometry/clearance plus door-zone reachability
  (`pathmere_world_definition_test`), and two widget tests:
  `door_transition_test` (real Village_1 -> bakery -> Village_1 round trip with
  `RegionChanged`, 310x226 map sprite, entry at `(0, 60)` facing up, exit at
  `(-363, -140)` facing down, and a dialogue-zone command doing nothing) and
  `game_screen_door_test` (Enter button -> interior -> Exit button, and the
  welcome sign still opening dialogue). `echoes_game_map_test` now asserts the
  sprite follows the world bounds instead of 1600x1200.
- **Validation:** `dart format --output=none --set-exit-if-changed lib test`
  0 changed (222 files), `flutter analyze` 0 issues, `flutter test` 582 passed,
  `flutter build apk --debug` succeeded.
- **Limitations:** the interiors were verified by unit tests and engine/widget
  tests driving the fade and swap, not by a manual device playthrough, and the
  map art was not inspected on screen. The HUD still shows the starting
  definition's `Pathmere — …` pill (and `/battle` still reads
  `widget.definition`) after entering an interior, because the region label was
  not part of this phase. Interiors have no NPCs, so `pathmereNpcCharacterIds`
  is unchanged.

### Phase 3C.2 — Full building, sign, and perimeter solid collision (`1c214e2`)

- Replaced tiny window/door cutouts in `pathmere_village_1.json` with full-structure
  bounding boxes measured from `Village_1.png` (22 solid areas: top/bottom perimeters,
  13 mint houses, left storefront, bakery, cafe, two-story wooden house, welcome sign,
  shop tent, lamp post).
- Top perimeter height 64px, bottom perimeter starts at pixel y=1088 (world top 488).
- Spawn remains (450, 0); Turin trailing spawn (450, -48) clear of all solids.
- Strengthened `pathmere_world_definition_test.dart`: >=18 solids, no duplicates,
  sample centers blocked, road corridor and spawns walkable.
- Validation: format exit 0, analyze 0 issues, tests 296 passed, debug APK built.

### Phase 3C.1 — Pathmere Village_1 map integration (uncommitted)

- Registered `assets/maps/regions/pathmere/` in `pubspec.yaml`.
- Authored `assets/maps/regions/pathmere/pathmere_village_1.json` (schema v1,
  1600×1200 bounds, spawn (450, 0), solid footprint boxes for borders/buildings/
  sign/tent, optional `backgroundImageAsset`).
- `WorldDefinition` gained optional `backgroundImageAsset`; codec parses it
  backward-compatibly (existing fixtures without it still parse).
- Default `AssetWorldDefinitionRepository` asset path now points to the Pathmere
  JSON; `development_world.json` and `createDevelopmentWorldDefinition()` untouched.
- Added `MapImageLoader` contract in `lib/game/world/` with `AssetMapImageLoader`
  implementation in `lib/app/loaders/` (RootBundleAssetByteSource +
  FlutterImageDecoder); exposed via `mapImageLoaderProvider`.
- `GameScreen` loads the map `ui.Image` alongside character resources with the
  same ownership/disposal lifecycle; failure surfaces the error view.
- `EchoesGame` renders the map as a centered 1600×1200 `SpriteComponent` at
  background priority (replacing `TemporaryBackground`/`TemporaryGroundGrid`
  when present; fallback retained), disposes the image idempotently.
- `SolidObstacle.debugVisible` defaults to true in placeholder mode and false
  when map art is present.
- Added focused tests (codec parse, real-asset decode, sprite render/disposal,
  GameScreen failure path). Test count 292.

## Completed phases

| Phase | Commit | Scope |
| --- | --- | --- |
| Phase 1 — Foundation | `765d08d` (+`347ff39` Gradle wrapper) | Flutter shell, landscape, theming, navigation, Riverpod wiring, event contract, tests. |
| Phase 2A — Flame integration | `91463cc` | Flame game hosted by `GameScreen`, temporary backdrop, `GameReady`/`GameLoadFailed`, readiness/error UI. |
| Phase 2B — Movement, joystick, camera | `356f1d2` | Placeholder player, pure movement, touch joystick, ground grid, camera follow. |
| Phase 2C — Bounds and collision | `8aef7e7` | Temporary world, solid placeholders, pure AABB collision, zoom-aware camera clamp. |
| Phase 2D — World definition and spawn | `226e1d5` | Domain world contract, spawn validator, development fixture, geometry adapter, Float32 precision correction. |
| Phase 2E.1 — JSON content pipeline | `53e2a42` | Schema v1 fixture, pure-Dart codec with path-specific failures, asset text source, repository contract and implementation. |
| Phase 2E.2 — Application integration | `53e2a42` | Riverpod providers, `GameScreen` loading/content-error/ready states, engine from the loaded definition, widget and lifecycle tests. |
| Phase 3A.1 — Animation domain and codecs | `5b47400` | Animation domain types, per-state direction requirements, strict manifest/atlas codecs, cross-validation. |
| Phase 3A.2 — Asset-backed repository | initial commit `3aa9198` was broken; repaired by `0bd46da`; history intentionally left unchanged | Domain repository contract, immutable `CharacterAnimationSet`, `AssetCharacterAnimationRepository` with safe path resolution and path-aware failures; recovery replaced non-existent `FlameSvgRepository`/`CharacterAnimationManifestRepository`/`assertions.dart` with the approved `AssetTextSource`. |
| Phase 3A.3.1 — Protagonist and Turin metadata | `3fd1b38` | Manifests, atlas normalization and asset moves into `animations/body/...` for both characters. |
| Phase 3A.3.2 — Decoded image loading | `a3891b1` | `AssetByteSource`, `ImageDecoder`, `CharacterImageSet`, `AssetCharacterImageRepository`, real-asset tests. |
| Phase 3A.3.3 — Flame adapter and resources | `58fba4a` | `FlameCharacterAnimationAdapter`, `CharacterAnimationResources`, ownership encapsulation, docs. |
| Phase 3A.4 / 3A.4.2.1–3A.4.2.2 — Player, game root, screen | `87e9017` | Player component with sprite animation, `EchoesGame` root, `GameScreen` UI, player animation tests. |
| Phase 3A.4.2.3 — Injectable protagonist loading | `cf28036` | Loader contract, composition-layer loader, plain provider, explicit resource ownership, loader tests. |
| Phase 3A.4.2.4 — GameScreen test overrides | `6a9306c` | Shared `test/support` helper; four GameScreen widget tests override the loader instead of loading real assets under fake async. |
| Phase 3A.4.2.5 — Codec test fix | `078afa6` | One-line fix: expected path `$.requirements.bodyStates`; the codec was correct. |
| Phase 3A.4.3.1 — `CharacterImageSet` moved to `lib/services/assets` | `991865b` (rename) + `078afa6` (imports and doc) | Type now at `lib/services/assets/character_image_set.dart` (byte-identical); five imports repointed; `project_structure.md` `services/assets/` bullet updated. `lib/game` no longer imports `lib/data`. |
| Phase 3A.6 — Protagonist directional idle | `a3dacb9` | Four facing-specific idle entries plus an idle facing requirement in the protagonist manifest; player idle selection follows `_facing`; tests and handoff updated. |
| Phase 3B.1 — Turin companion trailing follow | uncommitted | Generalized loader to `loadCharacter(id)`; new `TurinComponent` with directional idle/walk from own movement; `CompanionFollow` trailing-follow helper; `EchoesGame`/`GameScreen` load and dispose both characters; tests updated. |
| Phase 3C.2 — Full-structure solids | `1c214e2` | Pathmere solid areas replaced with full building/sign/perimeter bounds measured from `Village_1.png`. |
| Phase 4A.1 — Interaction triggers and dialogue | `77e6d60` | `GameCommand`/`GameCommandBus`, interaction events, optional `interactionZones`, dialogue domain/codec/repository/controller, dialogue overlay, welcome-sign content. |
| Phase 4B.1 — Overworld HUD and inventory shell | `4210913` | `MovementGate`, optional `displayName`/`objectiveLabel`, inventory domain and controller, `OverworldHudOverlay`, `InventoryOverlay`, screen wiring, 41 new tests. |
| Phase 4C.0 — Documentation drift audit | none (read-only) | Audited README, `AppConstants`, `overview.md`, `project_structure.md`; no files modified. |
| Phase 4C.1 — Documentation and constant sync | `a18fdd3` | `phaseLabel` now `Phase 4B · Overworld & HUD` with a boot-test assertion; README, `overview.md`, `project_structure.md` rewritten to the Phase 4B.1 codebase. |
| Phase 4C.2 — HomeScreen entry copy | `2de9b22` | "OPEN ENGINE SHELL" -> "ENTER PATHMERE"; "No gameplay implemented yet" -> Pathmere entry sentence; boot test asserts the new copy and the absence of the old strings. |
| Phase 5A.1 — Local save persistence foundation | `28f81a5` | Drift/SQLite save layer, `GameSaveSnapshot` domain, engine position events and restore spawn, `SaveController`, SAVE in the inventory, CONTINUE on the home screen, 39 new tests. |
| Phase 7A.1 — Combat and dodge-box foundation | `3ab6541` | Pure-Dart combat state/engine/dodge simulation, `CombatController`, `DodgeCompleted`, Flame dodge arena, `BattleHud`/`BattleScreen`, debug encounter trigger, 30 new tests. |
| Phase 8A — Scene transitions, menu and audio | `0cb882b`, `eb12f9b`, merge `75b15a2` | `SceneEdgeLink` and `SceneFade` edge transitions between the two Pathmere villages, `SceneLoader`/`AssetSceneLoader`, `Village_2.png` with 42 collision solids, opening sequence, menu video and soundtrack. Undocumented until 8A.1. |
| Phase 8A.1 — Pathmere Village_2 and region-aware save/continue | uncommitted | Region catalog and region-keyed provider, `RegionChanged`, NPC and interaction-zone scene swaps, Aster/Nia relocated to Village_2, save/continue by region, dependency and test-import repairs, 39 new tests. |
| Phase 5A.2 — Documentation sync for the local save | uncommitted | `phaseLabel` now `Phase 5A · Overworld & Local Save`; README, `overview.md`, `project_structure.md` and this handoff describe the shipped Drift save layer, the `save` feature and the 412-test baseline. Documentation only. |

**Commit split for the 3A.4.2.5 and 3A.4.3.1 rows:** `991865b` and `078afa6`
together contain the move, the `project_structure.md` line, this handoff rewrite
and the codec test fix. `991865b` is the rename **only** — its imports still point at the old
`lib/data/models/` path, so that commit does not compile on its own; `078afa6`
adds the import edits and documents. Both commits carry the same message,
`test(characters): expect full requirements path in duplicate-state failure.`,
which describes only the codec line. History was intentionally left unchanged.

Asset-only commits `8346423` and `75aa9cd` (merged in `99833b4`) added the
remaining protagonist combat material and moved the walk source files.

## Character assets (current state)

All character PNG/atlas pairs are registered `flutter.assets` folders and are
loaded by the real asset pipeline.

**Protagonist** (`assets/images/characters/protagonist/animations/body/`):

| Entry | Frames | Notes |
| --- | --- | --- |
| `idle/idle.json` | 6 | Single **non-directional** entry; all directions share it. It is the combat set's idle (sword pose), renamed from `animation/combat/idle.*` in `3fd1b38`. Kept intentionally in Phase 3A.6 but no longer requested by the player. |
| `idle/idle_{down,left,right,up}.json` | 1 each | Directional overworld idle, added in `e1152c8` and referenced since Phase 3A.6. 19 x 38 frames at 100 ms, deliberately static. This is what standing uses. |
| `walk/walk_{down,left,right,up}.json` | 4 each | |
| `attack/attack.json` | 8 | `loop: false`. |

**Turin** (`assets/images/characters/turin/animations/`): `body/idle/idle_{down,left,right,up}`
(1 frame each), `body/walk/walk_{down,left,right,up}`, `reactions/charge`
(14 frames), `reactions/surprised` (1 frame), and `portraits/{angry,for_real,happy,normal,sad,worried}`.

Conventions: body frame canvas is per character and per set (protagonist walk and
directional idle 19 x 38, combat idle 36 x 38; Turin 64 x 64), `<state>_<direction>`
naming matching the positive-Y-down world convention, horizontal strips at 100 ms
per frame,
`rotated:false`/`trimmed:false`, empty `frameTags` (state and facing come from
file names), and `meta.image` absolute Windows paths that must not be used at
runtime. Character manifests are `assets/game_data/characters/{protagonist,turin}.json`.

## Architecture constraints

- Keep Flutter UI, game simulation and domain logic separated.
- Domain code must not import Flutter, Flame, Drift or HTTP packages.
- Flame components must not access databases, repositories or Flutter widgets.
- Flutter widgets must not reach into Flame components; UI-to-engine intent goes
  through an explicit command/controller layer when one exists.
- Use repository abstractions and dependency injection, not global mutable
  singletons.
- Riverpod is the application-level state mechanism; simulation state stays in
  the Flame game and Riverpod mirrors only UI-relevant state.
- Separate commands (requests to act) from events (notifications that actions
  occurred).
- Keep features modular and avoid circular dependencies.
- Follow `docs/development/development_guidelines.md` for naming and file layout.

## Test baseline (verified 2026-12-18, Phase 18B)

| Command | Output |
| --- | --- |
| `dart format lib test` | `Formatted 338 files (0 changed)`, exit 0 |
| `flutter analyze` | `No issues found!`, exit 0 |
| `flutter test` | `851 passed`, 0 failures, exit 0 |

The count grew 288 -> 332 -> 373 -> 412 -> 455 -> 478 -> 482 -> 512 -> 551 ->
734 -> 844 -> 851 across Phases 3C.2, 4A.1, 4B.1, 5A.1, 6A.1, 6B.1a, 6B.1b,
7A.1, 8A.1, 15, 17B and 18B; the phase sections below record which tests each
phase added.
`app_boot_test.dart` covers the opening sequence and main menu.

Drift tests use `SaveDatabase(NativeDatabase.memory())`; no file is written and
no platform channel is involved, so they run in `flutter test` without extra
native setup.

Phase 3A.6 moved the count from 262 to 265 and touched four test files:
`player_animation_test.dart` (initial idle is `idle/down`; stopping after walking in
all four directions; a later movement selects its own directional idle; the
directional idle is a single 100 ms frame), `character_animation_real_assets_test.dart`
(protagonist now reports 10 body animations and 10 atlases, four directional idles of
one 19 x 38 frame at 100 ms, the preserved null-facing idle, and a new test that the
idle requirement demands all four facings), and the count assertions in
`character_flame_animation_real_assets_test.dart` and
`character_image_real_assets_test.dart` (6 -> 10). Every directional idle is also
built end to end by the real-asset Flame adapter test, which iterates all body
animations.

Previous counts recorded in this document (217, 237, 262) are obsolete. Widget tests
that build real character resources must do so through `tester.runAsync` and
override `characterAnimationResourcesLoaderProvider`; the shared helper is
`test/support/character_animation_test_support.dart`.

The codec test failure recorded here earlier was **not pre-existing**: commit
`3aa9198` changed the test's expected path from `$.requirements.bodyStates` to
`$.bodyStates` while the codec kept emitting the full path. Phase 3A.4.2.5 fixed
the test; the codec was correct and unchanged.

## Known risks

1. **Unreferenced staged art:** `assets/images/characters/protagonist/animation/combat/end.{json,png}`
   and `item_use.{json,png}`, plus the five `.ase` source files under
   `animations/body/walk/`, are staged art for later work. Nothing references
   them (`protagonist.json` points only at `animations/body/...`, and only those
   folders are in `pubspec.yaml`), but they are intentional: do not delete them.
   The four `idle/idle_<facing>` pairs are now referenced by the protagonist
   manifest (Phase 3A.6) and are not part of this list.
2. **Documentation status:** `README.md`, `AppConstants.phaseLabel`,
   `docs/architecture/overview.md` and `docs/architecture/project_structure.md`
   were synchronised with the Phase 5A.1 codebase in Phase 5A.2. Re-check them
   when a phase changes a layer boundary, the asset registration, the save shape
   or the test count. `test/widget/app_boot_test.dart` asserts the phase label,
   the Pathmere entry copy and the absence of the old strings.
3. **Unapproved design areas:** tile data/tile size, final world size and solid
   layout, long-term collision approach (custom resolver vs Flame hitboxes), and
   puzzle mechanics remain undecided. The save model is now fixed for the single
   `primary` slot (region id, player position, item ids/quantities); multi-slot
   selection, cloud sync and quest/flag persistence are still unapproved.
4. **Commit hygiene:** stage by name (`git add <path>`) so unrelated
   work-in-progress never rides along; `git mv` stages the rename automatically,
   which is how the 3A.4.3.1 move ended up split across two commits (see the
   completed-phases note above).

## Documentation status (Phase 5A.2)

The drift audited in Phase 4C.0 is fixed for the four documents below. This
section replaces the former "Doc drift not yet fixed" list.

| Document | Now states |
| --- | --- |
| `README.md` | Phase 5A status, the seven implemented systems including the Drift/SQLite single-slot save, the explicit unimplemented list, and JSON pipeline plus Drift save present / cloud sync not yet added |
| `lib/core/constants/app_constants.dart` | `phaseLabel = 'Phase 5A · Overworld & Local Save'`, asserted by `test/widget/app_boot_test.dart` |
| `docs/architecture/overview.md` | `core/commands/` and events with the real listener subscription (no `StreamBuilder`), `PlayerPositionChanged` and `initialPlayerPosition`, the `save` feature with `SaveDatabase` / `DriftSaveRepository` / `SaveController` / `pendingRestoreProvider`, and planned multi-slot and sync work |
| `docs/architecture/project_structure.md` | ground-truth tree with `data/database/` and `features/save/`, 12 registered asset folders, populated vs reserved feature roots, `application/` layer convention, 45 unit / 20 widget / 2 support files and 412 tests |

Architecture documents are kept current with each phase from 4C.1 onward; the
handoff no longer tracks a separate drift list.

## Next recommended task

Review the uncommitted Phase 8A.1 slice (Village_2 content, region-aware
save/continue), then decide whether the next step is combat content/schema
(enemy and skill JSON), Chapter 1 encounter integration, or making the HUD and
`BattleScreen` read the engine's live region. Do not deploy or push until
reviewed.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.

### Phase 10B — Flutter client online services, offline-first sync queue & checksum validation (uncommitted)

Builds on Phase 10A.1 (`9729629`). Adds the Flutter-side online layer while
keeping the game 100% offline-first. Local save never fails because cloud
queueing fails.

- Dependencies: `crypto: ^3.0.6`, `http: ^1.3.0`. `AppConstants.saveSchemaVersion`
  bumped from `2` to `3`; added `defaultBackendBaseUrl = 'http://localhost:8080'`.
- Save envelope: `lib/core/crypto/save_envelope.dart` (`SaveEnvelopeCodec`) with
  deterministic JSON, XOR/base64 stream cipher, SHA-256 checksum over the encoded
  payload, and `decodeAndVerify` that checks the checksum before decoding.
- Client PEGI-7 filter: `lib/core/filters/pegi7_content_filter.dart`
  (`Pegi7ContentFilter`), matching backend rules for profanity, email, phone,
  street addresses and external URLs.
- Online domain: `auth_session.dart`, `cloud_save_record.dart`,
  `community_post.dart` (incl. `QueuedCommunityDraft`), `online_repository.dart`.
- HTTP repository: `lib/features/online/data/http_online_repository.dart`
  (`HttpOnlineRepository`) mapping HTTP/network errors into `AppFailure`
  subclasses.
- Drift schema v3: `SaveDatabase` migration creates `offline_sync_queue`
  (`id`, `operation_type`, `dedupe_key`, `payload_json`, `created_at_utc`,
  `attempt_count`); `DriftOfflineSyncRepository` upserts by `dedupe_key`.
- Controllers: `AuthController`, `CloudSyncController` (flush queue, restore with
  previous-backup fallback), `CommunityHubController` (local PEGI-7 rejection,
  online publish, offline draft queueing).
- `SaveController.saveNow()` now persists locally then enqueues a
  `SaveEnvelope` best-effort.
- Providers registered in `lib/app/providers/game_providers.dart`.
- Tests: `test/unit/save_envelope_test.dart`,
  `test/unit/pegi7_content_filter_test.dart`,
  `test/unit/http_online_repository_test.dart`,
  `test/unit/offline_sync_queue_test.dart`,
  `test/unit/community_hub_controller_test.dart`; updated
  `drift_save_repository_test.dart` and `save_controller_test.dart` to schema v3.
- Validation: `dart format` 0 changed, `flutter analyze` 0 issues,
  `flutter test` 632 passed, `flutter build apk --debug` succeeded.
- No staging, commit or push performed.

## AWS Organization SCP Constraint & Hybrid Backend Runtime (2026-12-07)
- IAM user `fox` in account `773005956465` is subject to organization SCP
  `arn:aws:organizations::506192652778:policy/o-akvomesqda/service_control_policy/p-1ng36cgw`.
- Permitted: `s3:ListBuckets`, `s3:HeadBucket`, `s3:GetObject`, `s3:PutObject`,
  `wafv2:ListWebACLs`.
- Denied: `ecr:*`, `ec2:*`, `ecs:*`, `rds:*`, `elasticache:*`, `s3:CreateBucket`.
- `echoes-of-logic-saves-773005956465` could not be created; `infra/aws-s3/` was
  removed after the failed Terraform apply. The SCP-safe S3-only root remains
  available only if account permissions change.
- Live hybrid backend smoke test succeeded against `http://localhost:8080`:
  - register -> JWT issued
  - `PUT /api/v1/saves/slot_1` -> `{"status":"ok","slotId":"slot_1"}`
  - `GET /api/v1/saves/slot_1` -> restored encrypted payload and checksum
  - `POST /api/v1/community/posts` -> approved community post created
  - S3 object verified at
    `s3://sagemaker-section-9-bucket/4a5bbca0e3e57899ad72f3e1d330276b/slot_1/latest.json`
- Temporary Dart backend process was stopped cleanly after verification.

## Live Amazon S3 Round-Trip Verification (`echoes-of-logic-bucket`, 2026-12-07)
- Bucket: `echoes-of-logic-bucket` (region `eu-north-1`).
- AWS SCP note: user `fox` in account `773005956465` remains subject to
  organization SCP `arn:aws:organizations::506192652778:policy/o-akvomesqda/service_control_policy/p-1ng36cgw`.
  Existing buckets can be used; `s3:CreateBucket` remains denied.
- Live backend smoke test against `http://localhost:8080` succeeded:
  - register -> JWT issued
  - `PUT /api/v1/saves/slot_1` -> `{"status":"ok","slotId":"slot_1"}`
  - `GET /api/v1/saves/slot_1` -> restored payload and checksum identically
  - `POST /api/v1/community/posts` -> PEGI-7 approved post created
  - S3 object verified at
    `s3://echoes-of-logic-bucket/4947fbed917d1062b5180096b4cc5468/slot_1/latest.json`
- Smoke-test S3 object was removed after verification.
- Temporary Dart backend process was stopped cleanly.
- `backend/docker-compose.yml` S3 bucket default/example updated to
  `echoes-of-logic-bucket`.
