# Session Handoff

Last updated: 2026-12-03

- Branch: `main`
- Latest commit: `6a9306c` — `test(game): override the protagonist loader in GameScreen widget tests`
- `origin/main` is at `99833b4`; HEAD is **2 commits ahead** (`cf28036`, `6a9306c`). Not pushed.
- Working tree: uncommitted `test/unit/character_animation_manifest_json_codec_test.dart`
  (Phase 3A.4.2.5, one line) and this documentation rewrite. Nothing staged,
  committed or pushed by the agent.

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
while moving and `bodyAnimation(idle)` (no facing) while standing, then renders
the ticker's current frame. `FlameCharacterAnimationAdapter` remains a
stateless, non-owning factory; `CharacterAnimationResources.dispose()` is the
single disposal entry point and is idempotent.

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
| Phase 3A.4.2.5 — Codec test expectation | uncommitted (working tree) | One-line fix: expected path `$.requirements.bodyStates`. |

Asset-only commits `8346423` and `75aa9cd` (merged in `99833b4`) added the
remaining protagonist combat material and moved the walk source files.

## Character assets (current state)

All character PNG/atlas pairs are registered `flutter.assets` folders and are
loaded by the real asset pipeline.

**Protagonist** (`assets/images/characters/protagonist/animations/body/`):

| Entry | Frames | Notes |
| --- | --- | --- |
| `idle/idle.json` | 6 | Single **non-directional** entry; all directions share it. It is the combat set's idle (sword pose), renamed from `animation/combat/idle.*` in `3fd1b38`. |
| `walk/walk_{down,left,right,up}.json` | 4 each | |
| `attack/attack.json` | 8 | `loop: false`. |

**Turin** (`assets/images/characters/turin/animations/`): `body/idle/idle_{down,left,right,up}`
(1 frame each), `body/walk/walk_{down,left,right,up}`, `reactions/charge`
(14 frames), `reactions/surprised` (1 frame), and `portraits/{angry,for_real,happy,normal,sad,worried}`.

Conventions: 64 x 64 body frame canvas, `<state>_<direction>` naming matching the
positive-Y-down world convention, horizontal strips at 100 ms per frame,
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

## Test baseline (verified 2026-12-03, working tree includes 3A.4.2.5)

| Command | Output |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | `Formatted 95 files (0 changed)`, exit 0 |
| `flutter analyze` | `No issues found!`, exit 0 |
| `flutter test` | `+262: All tests passed!`, exit 0 |

Previous counts recorded in this document (217, 237) are obsolete. Widget tests
that build real character resources must do so through `tester.runAsync` and
override `characterAnimationResourcesLoaderProvider`; the shared helper is
`test/support/character_animation_test_support.dart`.

The codec test failure recorded here earlier was **not pre-existing**: commit
`3aa9198` changed the test's expected path from `$.requirements.bodyStates` to
`$.bodyStates` while the codec kept emitting the full path. Phase 3A.4.2.5 fixed
the test; the codec was correct and unchanged.

## Known risks

1. **Layer inversion (pre-existing):** `lib/game/characters/character_animation_resources.dart:1`
   and `lib/game/characters/flame_character_animation_adapter.dart:3` import
   `package:echoes_of_logic/data/models/character_image_set.dart`, so `lib/game`
   depends on a `lib/data` type that owns `ui.Image`. It works, but it is a
   `game → data` edge that `project_structure.md` does not describe.
2. **Protagonist idle is the combat sword pose:** the single non-directional
   `idle` entry means every facing shares that pose. The adapter returns
   animations only for an exact facing match, so a facing-specific idle lookup
   returns `null`; the player deliberately requests idle without a facing.
3. **Stale unused assets:** `assets/images/characters/protagonist/animation/combat/end.{json,png}`
   and `item_use.{json,png}` are unreferenced by `protagonist.json`, unregistered
   in `pubspec.yaml`, and live beside the lower-case `animation/` folder; five
   `.ase` source files remain under `animations/body/walk/`.
4. **Sprite provenance unconfirmed:** the Character Design Bible is referenced as
   canonical but is not in `docs/design/`; do not infer style, scale or frame sets
   from the current images.
5. **Local commits not pushed:** two commits (`cf28036`, `6a9306c`) plus the
   uncommitted codec fix exist only locally.
6. **Documentation drift:** `README.md` and `AppConstants.phaseLabel` still
   describe Phase 1, and `docs/architecture/overview.md` /
   `project_structure.md` describe earlier code states. Only this handoff is kept
   current by request.
7. **Unapproved design areas:** tile data/tile size, final world size and solid
   layout, long-term collision approach (custom resolver vs Flame hitboxes),
   puzzle mechanics, and the save/Drift model remain undecided.

## Next recommended task

Awaiting planner decision.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.
