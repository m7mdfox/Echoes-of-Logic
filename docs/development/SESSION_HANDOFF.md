# Session Handoff

Last updated: 2026-12-03
Branch: `main`
Latest commit: `3aa9198` — `feat(characters): add asset-backed animation repository`
Git status: Phase 3A.1 and Phase 3A.2 are committed in `3aa9198`. Phase 3A.2
was recovered to use the approved `AssetTextSource` architecture (replacing
non-existent `FlameSvgRepository`/`CharacterAnimationManifestRepository`/
`assertions.dart`). Working tree contains the recovery edits (unstaged).
Nothing has been staged, committed or pushed by the agent.
Git baseline: Phase 2E is committed in `53e2a42`, Phase 3A.1 in `5b47400`,
and Phase 3A.2 in `3aa9198`. HEAD is 3 commits ahead of `origin/main`.

## How to use this document

This is a continuity aid, not a specification. Before proposing or implementing
anything, a future agent must:

1. Read `AGENTS.md` in full.
2. Inspect the relevant existing source files and documentation.
3. Verify repository state with `git status` and `git log`.

Do not treat summaries here as proof of current code behaviour. If this document
and the code disagree, the code and `AGENTS.md` take precedence.

## Confirmed decisions

These are approved and recorded in `AGENTS.md`; do not change them without
explicit permission.

- **Project:** *Echoes of Logic*, a 2D top-down pixel-art RPG for Android and
  iOS phones and tablets, landscape only.
- **Stack:** Flutter, Dart, Flame, Riverpod, GoRouter. Local persistence will
  use Drift and SQLite; game content will use JSON. New dependencies require
  technical justification.
- **Controls:** virtual joystick for world movement; a separate virtual
  joystick is planned for combat dodging. Defeat occurs at zero health.
- **Protagonist:** based on the supplied blue sprite's original outfit and
  visual identity; appearance is customizable; the wrist device is the planned
  signature artifact.
- **Turin:** a separate, friendly companion who follows the protagonist; his
  scarf is his signature accessory.
- **World:** Pathmere is the initial development region. Final assets must
  follow the approved Character Design Bible.
- **Canonical regions:** Order Kingdom (algorithms and computational thinking),
  Logic Palace (logic and decision making), Cycle Forest (loops and
  repetition), and Creation Factory (functions, variables, and data). The
  Chapter 1 Story Brief is the canonical source for these names and educational
  themes; the conflicting region structure in the project report is superseded.
- **Systems:** items are selected from inventory and consumed to apply
  configured effects; quests are obtained through dialogue; puzzle mechanics
  are not finalized.
- **Persistence:** offline-first; local saves are the primary mechanism; cloud
  synchronization is a future, optional feature.

## Phase 2D world definition contract

`lib/features/exploration/domain/` now owns the format-independent world
contract. It is pure Dart: no Flutter, no `dart:ui`, no Flame, no game
components, no UI widgets, no `core` imports.

| Type | Responsibility |
| --- | --- |
| `WorldPoint` | Immutable world-space coordinate; value equality. |
| `WorldBounds` | Validated rectangle (finite edges, positive extents), `centered()` factory, `contains()`; value equality. |
| `WorldSolidArea` | Validated axis-aligned solid area (finite values, positive width and height); value equality used for duplicate detection. |
| `WorldDefinition` | `id`, `bounds`, `spawnPoint`, unmodifiable `solidAreas`. Validates identity, spawn-inside-bounds and exact duplicate solids. |
| `PlayerSpawnValidator` | Validates a concrete collision-body rectangle (plain doubles) against the bounds and solids; no dependency on `PlayerComponent`. |
| `development_world_definition.dart` | The in-code temporary development fixture (`createDevelopmentWorldDefinition()`), retained as the engine default and as the JSON equivalence reference. |

Dependency direction: `lib/game → lib/features/exploration/domain` (allowed:
the engine layer may depend on domain contracts). Nothing in the domain layer
depends on the engine, presentation or data layers.

`lib/game/world/world_geometry.dart` adapts the definition to the engine types
the camera and resolver already use (`toGameWorldBounds`,
`toSolidObstacleRects`). `lib/game/world/world_bounds.dart` remains the
engine-space rectangle (validated, `centered()` retained for existing tests) but
is now derived only through the adapter; it is no longer an independent source
of world dimensions.

## Phase 2D spawn semantics

- `WorldDefinition.spawnPoint` is the player component position (visual center).
- The player collision body remains 18 x 12 centered `(0, 15)` from that
  position, so it spans `spawn.x ± 9` and `spawn.y + 9 … spawn.y + 21` in double
  precision terms.
- `PlayerComponent` requires an explicit `position`; it has no implicit
  `(0, 0)` default. `EchoesGame` passes the definition's spawn.
- Validation runs against the body the simulation will actually use, not the
  requested doubles. `EchoesGame.onLoad` creates the `Vector2` spawn and the
  `PlayerComponent`, reads `player.collisionBody` (the single authoritative body
  definition, Float32-backed from the stored position), and passes those four
  edges to `PlayerSpawnValidator.validateBody`.
- Nothing is added to the world until the body passes: no background, grid,
  obstacle, joystick or player. The player is created but not mounted, so a
  rejected spawn leaves no partially initialized playable world.
- The validator rejects a body that overlaps a solid area or extends outside
  the world bounds. Touching a boundary or a solid edge is allowed; only
  penetration is rejected. Invalid spawns are never relocated.
- Definition-level invariants throw `ArgumentError` at construction, so an
  invalid definition cannot reach the game at all. The spawn-body check runs in
  `EchoesGame.onLoad` inside the existing `try`: on failure the game emits the
  existing `GameLoadFailed` event and rethrows. Content loading is asynchronous
  (Phase 2E.2), but the engine still loads synchronously from a ready
  definition.

## Phase 2D spawn precision correction

Review reproduced a blocking defect in the first 2D implementation.
`PlayerSpawnValidator` validated the double-precision spawn point, while
`PlayerComponent.position` is a Float32-backed `Vector2` and the collision body
is rebuilt from the stored value. A spawn accepted as exactly touching a solid
edge could therefore be stored slightly penetrating, and
`PlayerCollisionResolver` does not depenetrate: it only blocks a step that
starts outside the obstacle, so the player could walk through it.

Reproduced with the real validator, `Vector2`, body reconstruction and
resolver, for example:

- Horizontal: obstacle left `180.000008`, spawn x `171.000008`, stored
  `171.00001525878906`, body right `180.00001525878906` - 7.26e-6 inside; three
  subsequent 2.56-unit steps moved the body further into the solid.
- Vertical: spawn y `165.000001`, stored `165.0`, body top `174.0` against a
  solid bottom of `174.000001`; moving up passed through the solid.
- World bounds behaved benignly (the resolver clamps an outward-pressing body
  back to the boundary and never pushes it further out), but the same class of
  error was present in validation.

Correction:

- `PlayerSpawnValidator` no longer knows the spawn point or body dimensions. It
  has one entry point, `validateBody`, which takes the body's `left`, `top`,
  `right` and `bottom` and checks world containment and solid overlap. Domain
  purity is unchanged: no `dart:ui`, Flame or Flutter types.
- `EchoesGame` validates `player.collisionBody` after constructing the component
  at the Float32 spawn and before adding anything to the world, so there is no
  second calculation of the body and no rounding gap between validation and
  simulation.
- The previously added plain-double body constants were removed from
  `PlayerComponent`; `collisionBody` is the single authoritative geometry.
- Regression coverage: `test/unit/player_spawn_geometry_test.dart` (9 tests)
  covers the reviewed horizontal and vertical cases, a fractional edge
  approached from the right, exact touching that stays valid, a world-boundary
  case that only penetrates after conversion, the body offset being applied to
  the stored position, and repeated updates in both directions confirming the
  player cannot pass through an obstacle. A widget test rejects the Float32
  case end to end and asserts that no obstacle or background was added.

## Phase 2D approved temporary configuration

These are temporary development values, not final Pathmere content, world
dimensions, map geometry, obstacle designs or gameplay decisions. They live in
`createDevelopmentWorldDefinition()` and are mirrored exactly by the
development JSON fixture.

- Development world identity: `development-world`.
- Playable world: `1200 x 900` world units, centered at `(0, 0)`.
- Spawn: `(0, 0)`, which preserves the pre-2D starting position.
- Player visual size: existing `30 x 42`.
- Player collision body: `18 x 12`, centered `(0, 15)` from the visual center.
- Solid areas: exactly three temporary axis-aligned rectangles
  (`-360,-210 120x80`; `180,120 90x150`; `-90,240 180x60`).
- Collision: pure axis-separated AABB resolution with substeps for large
  movement deltas.
- Camera: custom zoom-aware clamp; when the visible world is smaller than the
  viewport, the camera centers on the world.
- Joystick: unchanged, under `camera.viewport`.
- Flame hitboxes are deliberately deferred.

`EchoesGame` derives bounds, rendered obstacles, collision geometry, camera
configuration and spawn from one definition; there is no second source of world
geometry. The `2400 x 2400` ground grid remains visual-only and does not define
playable bounds.

## Phase 2E.1 world-definition content pipeline

Authored world content now loads behind the unchanged `WorldDefinition`
contract. The format is hand-authored JSON, schema version 1.

| Layer | File | Responsibility |
| --- | --- | --- |
| Fixture | `assets/maps/development/development_world.json` | Schema version 1 document reproducing the development fixture exactly: `development-world`, `1200 x 900` centered bounds, `(0, 0)` spawn, three `solidAreas`. |
| Domain contract | `lib/features/exploration/domain/world_definition_repository.dart` | `WorldDefinitionRepository.loadWorldDefinition()`; no asset, JSON or Flutter dependency. |
| Data codec | `lib/data/serialization/world_definition_json_codec.dart` | Pure-Dart `WorldDefinitionJsonCodec.decode(String)`. |
| Data repository | `lib/data/repositories/asset_world_definition_repository.dart` | `AssetWorldDefinitionRepository`, default path `developmentWorldAssetPath`. |
| Service | `lib/services/assets/asset_text_source.dart` | `AssetTextSource` and `RootBundleAssetTextSource`, the only place that reads `rootBundle`. |

Schema decisions:

- Coordinates are world units with a centered origin and positive Y downward.
- `bounds` uses `width` and `height`; each solid area uses `left`, `top`,
  `width`, `height`.
- `spawn` is an absolute world point and is mandatory.
- The collection key is `solidAreas` (canonical; an earlier draft used
  `solids`, renamed before release because nothing consumed it).
- Unknown fields are rejected at every object level, so any schema change
  requires a version bump; schema version remains 1.
- The asset is registered under `flutter.assets` in `pubspec.yaml`.

Validation behaviour:

- The codec rejects malformed JSON, a non-object root, missing fields, incorrect
  types, unknown fields, unsupported schema versions and non-finite numbers
  (including `1e999`). Every failure is a `ContentFailure` whose message starts
  with the precise JSON path, for example `$.bounds.width`,
  `$.solidAreas[1].width` or `$.spawn`.
- Semantic rules are not duplicated: positive extents, spawn-inside-bounds and
  exact duplicate solids are enforced by the domain constructors, and the codec
  maps their `ArgumentError`s to path-specific `ContentFailure`s (`$.bounds`,
  `$.solidAreas[i]`, `$.solidAreas`, `$.spawn`, `$.id`).
- `RootBundleAssetTextSource` maps a missing or unreadable asset to
  `asset_unavailable` and invalid UTF-8 text to `asset_malformed`, preserving
  the stack trace. It accepts an injectable `AssetBundle` for tests and does not
  catch unrelated errors, so programming defects are not disguised as content
  failures.
- `AssetWorldDefinitionRepository` reads then decodes and lets
  `ContentFailure` propagate unchanged. Asset paths and JSON stay in `lib/data`
  and `lib/services`; the application layer only ever sees a
  `WorldDefinition`.
- `WorldDefinition`, its value objects and `EchoesGame` were not changed by this
  phase; the in-code fixture remains the engine default.

## Phase 2E.2 application integration

`lib/app/providers/game_providers.dart` owns the content wiring:

- `worldDefinitionRepositoryProvider` (`Provider<WorldDefinitionRepository>`)
  constructs `AssetWorldDefinitionRepository` with
  `RootBundleAssetTextSource`.
- `worldDefinitionProvider` (`FutureProvider<WorldDefinition>`) awaits
  `loadWorldDefinition()`. Automatic Riverpod retries are disabled on this
  provider only, because bundled content failures are deterministic and retrying
  would delay the visible failure state; synchronous providers are unaffected.

`GameScreen` is a `ConsumerWidget` with three content states:

- Loading: `LOADING WORLD` with a progress indicator; no engine is constructed.
- Content failure: `WORLD CONTENT FAILED TO LOAD` plus the `AppFailure` message
  when available, and RETURN HOME; no engine is constructed.
- Success: `_WorldGameView` is keyed by `ValueKey(world.id)` and creates exactly
  one `EchoesGame` in `initState` from that definition. The engine is hosted in
  `GameWidget` with its existing `loadingBuilder` and `errorBuilder`. The status
  overlay still reflects `GameReady` / `GameLoadFailed`, and the event
  subscription is cancelled in `dispose`. Lifecycle-triggered rebuilds reuse the
  same engine instance.
- The back button remains an overlay in all three states, so navigation and
  layout are preserved, and the widget still never touches Flame components.

Boundaries:

- `EchoesGame` still accepts an optional `WorldDefinition` and defaults to
  `createDevelopmentWorldDefinition()`; it gained no Riverpod, JSON, asset or
  repository imports.
- Content failures appear only in the content-error UI. Engine startup failures
  still emit `GameLoadFailed` and rethrow into `GameWidget`'s existing error
  path; there is no second error-reporting mechanism.
- The definition is cached for the application scope (the provider is not
  auto-dispose), so re-entering the screen reuses it instead of re-reading the
  asset. There is no reload or retry UI.

## Phase 3A.1 character animation contract

`lib/features/characters/domain/` owns the format-independent animation
contract. It is pure Dart: no Flutter, Flame, `dart:ui`, rendering, asset or
Riverpod dependency. `lib/data/serialization/` owns both JSON codecs and the
shared `json_reader.dart` helpers; `WorldDefinitionJsonCodec` was moved onto
those helpers with no behaviour change.

| Type | Responsibility |
| --- | --- |
| `BodyAnimationState` | Extensible lowercase snake_case state identifier with `idle` and `walk` constants; any new state can be constructed. |
| `CharacterFacing` | Extensible facing identifier with `down`/`left`/`right`/`up` constants; optional on a body animation, so no four-direction invariant exists. |
| `CharacterBodyAnimation` | `id`, `state`, optional `facing`, `atlasPath`, explicit frame keys, `loop`. |
| `CharacterReaction` | One-shot reaction: `id`, `atlasPath`, explicit frames; no state or loop flag. |
| `CharacterPortrait` | Static portrait: `id`, `atlasPath`, exactly one `frameKey`; not animatable. |
| `BodyAnimationRequirement` | One required body state with the directions that must each be animated for it; an empty `facings` list still requires the state. |
| `CharacterAnimationRequirements` | Per-state body requirements plus reaction and portrait ids; duplicate states, facings and ids rejected. |
| `CharacterAnimationManifest` | Character id, requirements, three animation collections; validates unique ids, one animation per state/facing pair and requirement coverage. |
| `CharacterAtlasFrame` | Decoded frame rectangle (`left`, `top`, `width`, `height`, `durationMs`); ints only, bounds checked. |
| `CharacterAtlasMetadata` | Image size plus unmodifiable frame-key map; rejects empty atlases, blank keys and frames outside the image. |
| `CharacterAnimationValidator` | Cross-checks manifest atlas paths and frame keys against decoded atlas metadata. |

Manifest schema (version 1, `assets/game_data/characters/<character_id>.json`):

- Root: `schemaVersion`, `id`, `requirements`, `bodyAnimations`, `reactions`,
  `portraits`; all required, collections may be empty, unknown fields rejected.
- `requirements`: `bodyStates`, `reactions`, `portraits` arrays; coverage is a
  floor, never a closed list. Each `bodyStates` entry is an object with `state`
  and optional `facings` (`[{"state":"walk","facings":["down","up"]}]`), so a
  required state can also require specific directions.
- Body animation: `id`, `state`, optional `facing`, `atlas`, `frames`, `loop`.
- Reaction: `id`, `atlas`, `frames`. Portrait: `id`, `atlas`, `frame`.
- `frames` is the explicit playback order. Frame names and atlas key order are
  never parsed to infer order; `meta.frameTags` is accepted and ignored.
- Display height, rendering scale, anchor and visual offset are deliberately
  absent from the contract.
- `atlas` values are relative forward-slash asset paths; absolute, backslash
  and `..` paths are rejected.

Validation rules:

- Manifest codec: malformed JSON, non-object root, missing/typed fields,
  unknown fields at every level, unsupported schema versions, blank ids and
  frame keys, empty frame lists, invalid state/facing identifiers, duplicate
  ids, duplicate state/facing pairs and unmet state or direction coverage, all
  as path-specific
  `ContentFailure`s (`$.bodyAnimations[0].state`, `$.requirements.portraits`).
- Atlas codec: decodes LibreSprite/Aseprite hash-format JSON from frame
  rectangles, image size and durations only; it never opens or decodes the PNG
  and ignores `meta.image` (absolute Windows paths are accepted and unused).
  Rotated or trimmed frames are rejected as `unsupported_atlas_feature`;
  `sourceSize` and `spriteSourceSize` must match the untrimmed frame; frames
  must fit inside `meta.size`; duration must be a strictly positive integer
  (zero and negative values are rejected at `$.frames.<key>.duration`).
- `CharacterAnimationValidator` throws `ArgumentError` for a referenced atlas
  that was not supplied or a frame key absent from its atlas.
- No repository, provider, `rootBundle`, image or Flame code was added, and no
  character image is registered in `pubspec.yaml`.

## Phase 3A.2 character animation repository

`CharacterAnimationRepository` (domain) and `AssetCharacterAnimationRepository`
(data) load a character's complete animation metadata behind one call:

```dart
Future<CharacterAnimationSet> loadCharacterAnimationSet(String characterId)
```

Asset and path rules:

- Manifests live at `assets/game_data/characters/<characterId>.json`
  (`characterAnimationAssetDirectory`); the directory is injectable.
- Manifest `atlas` values are asset-root-relative (`assets/...`). Paths outside
  the asset root, backslash paths, empty segments and `.`/`..` segments are
  rejected as `invalid_asset_path` before any atlas is read.
- Character ids must be a single safe path segment (`^[A-Za-z0-9_-]+$`), so
  separators, dots, absolute paths and traversal never reach the asset source
  (`invalid_character_id`, no reads).
- Every atlas referenced by body animations, reactions and portraits is read
  exactly once, in deterministic first-reference order.
- The decoded manifest id must equal the requested character id
  (`character_id_mismatch`, prefixed with the manifest asset path).

`CharacterAnimationSet` is the completed result: the decoded manifest, atlas
metadata keyed by declared asset path, and read-only animation lists. It copies
its inputs and enforces a closed world — every referenced atlas must be present
and no unreferenced atlas may be supplied.

Failure handling:

- Missing manifest or atlas: the `AssetTextSource` `ContentFailure`
  (`asset_unavailable`) propagates unchanged with the asset path.
- Malformed manifest: the manifest codec's `ContentFailure` propagates
  unchanged.
- Malformed atlas: re-thrown as `ContentFailure` with message
  `Atlas "<assetPath>": <codec message>`, preserving the original `code` and
  stack trace.
- Missing atlas entry or unknown frame key from `CharacterAnimationValidator`:
  converted from `ArgumentError` to `ContentFailure`
  `invalid_frame_reference`, prefixed with the manifest path; the validator
  message names the animation and atlas/frame.
- Only expected `ArgumentError`/`ContentFailure` cases are converted; other
  errors propagate as programming defects. No fallback character data exists.

Boundaries: codecs validate their own documents, the repository resolves paths
and orchestrates loading, the validator performs cross-file frame checks, and
the set represents the validated result. No PNG is opened, no image is decoded,
no provider or asset registration was added, and no gameplay code was touched.

## Character asset status (committed)

HEAD is `3f8c49c`. The four commits after `226e1d5` are character-asset work
only:

| Commit | Subject |
| --- | --- |
| `91d4d56` | `walk dir` (added a temporary placeholder text file) |
| `05de0b1` | `Turin walk animation` (walk atlases) |
| `c26bb3a` | Delete of that placeholder `.../walk/type shi` |
| `3f8c49c` | `rest of Turin animation` (idle, react and dialogue portraits) |

`git diff --name-status 226e1d5..HEAD` shows only additions under
`assets/images/characters/turin/` (32 files, 552 insertions). There are no
application-code, `pubspec.yaml`, schema, test or documentation changes in that
range. The placeholder text file was added and removed again, so its net effect
is zero. These committed assets are separate from the Phase 2E work committed in
`53e2a42`.

Actual Turin inventory: PNG RGBA8888 plus one LibreSprite/Aseprite 1.3 JSON
atlas per image, every frame `rotated:false`, `trimmed:false`, `duration:100` ms.

| Folder | Animations | Frames | Frame size |
| --- | --- | --- | --- |
| `animations/idle/` | `idle_down`, `idle_left`, `idle_right`, `idle_up` | 1 each | 64 x 64 |
| `animations/walk/` | `walk_down` | 4 | 64 x 64 |
| | `walk_up` | 4 | 64 x 64 |
| | `walk_left`, `walk_right` | 2 each | 64 x 64 |
| `animations/react/` | `charge` | 14 | 78 x 47 |
| | `suprised` | 1 | 64 x 64 |
| `animations/Dialogue sprites/` | `angry`, `for_real`, `happy`, `normal`, `sad`, `worried` | 1 each | 52-53 x 50 |

Confirmed conventions:

- Body sprites use a 64 x 64 frame canvas; JSON frame rectangles and
  `sourceSize` match the PNG size, with no trimming or rotation.
- Names follow `<state>_<direction>` for `down`, `left`, `right` and `up`,
  matching the positive-Y-down world convention.
- Frames are horizontal strips at 100 ms per frame.

Limitations of the committed set (do not assume it is complete or regular):

- `walk_down.png` is paired with `walk_down_1.json`, unlike every other pair.
- Walk frame counts differ by direction (4 for down/up, 2 for left/right).
- Frame sizes differ across categories (64 x 64, 78 x 47, 52-53 x 50).
- `frameTags` is empty in every atlas, so state and direction come from file
  names, not metadata; frame keys contain spaces and indices.
- `meta.image` holds absolute Windows source paths and must not be used at
  runtime.
- The folder `Dialogue sprites` contains a space and inconsistent capitalisation;
  `suprised` is misspelled; `.gitkeep` files remain beside populated folders.
- No attack, hurt, defeat or dialogue-body animations exist, and none of these
  images is registered under `flutter.assets` (only `assets/maps/development/`
  is bundled).
- No protagonist artwork is present: `assets/images/characters/protagonist/`
  contains only `.gitkeep`. Protagonist artwork is currently being developed and
  is not in the repository yet; do not infer its style, scale or frame set from
  the Turin assets.

Nothing in `lib/game` loads or renders these images yet: the player is still the
procedural placeholder and Turin has no component.

## Architecture constraints

Summarised from `AGENTS.md` and `docs/architecture/`; details remain in those
documents.

- Keep Flutter UI, game simulation and domain logic separated.
- Domain code must not import Flutter, Flame, Drift or HTTP packages.
- Flame components must not access databases, repositories or Flutter widgets.
- Flutter widgets must not reach into Flame components; UI-to-engine intent
  must go through an explicit command/controller layer when that layer exists.
- Use repository abstractions for data access and dependency injection instead
  of global mutable singletons.
- Riverpod is the application-level state mechanism. Simulation state stays in
  the Flame game; Riverpod mirrors only UI-relevant state.
- Separate commands (requests to act) from events (notifications that actions
  occurred).
- Keep features modular and avoid circular dependencies.
- Follow `docs/development/development_guidelines.md` for naming, file
  organisation, error handling, testing and commit conventions.
- Required validation before delivery: `dart format`, `flutter analyze` with
  zero issues, and relevant `flutter test` runs. Do not claim a check passed
  unless it was executed.

## Completed phases

| Phase | Commit | Scope |
| --- | --- | --- |
| Phase 1 — Foundation | `765d08d` (plus `347ff39` for the Gradle wrapper) | Flutter project shell, landscape setup, theming, navigation, Riverpod wiring, event contract, tests. |
| Phase 2A — Flame integration and engine lifecycle | `91463cc` | Flame game hosted by `GameScreen`, temporary backdrop, engine lifecycle events (`GameReady`, `GameLoadFailed`), readiness/error UI. |
| Phase 2B — Player movement, virtual joystick and camera following | `356f1d2` | Placeholder player, pure movement calculation, touch joystick, temporary world-space ground grid, camera follow. |
| Phase 2C — World boundaries and solid-obstacle collision | `8aef7e7` | Temporary `1200 x 900` world, three solid obstacle placeholders, pure AABB collision with substeps, zoom-aware camera clamp, tests. |
| Phase 2D — World definition and validated spawn | `226e1d5` | Domain world contract, pure spawn validator, single development fixture, engine geometry adapter, spawn-driven player start, Float32 spawn precision correction, tests. |
| Phase 2E.1 — World definition JSON content pipeline | `53e2a42` | JSON schema v1 fixture, pure-Dart codec with path-specific failures, asset text source, domain repository contract, asset repository implementation, focused tests. |
| Phase 2E.2 — World definition application integration | `53e2a42` | Riverpod world-definition providers, `GameScreen` loading/content-error/ready states, engine created only from the loaded definition, provider and widget tests, plus screen-level engine-failure and navigation lifecycle follow-up tests. |
| Phase 3A.1 — Character animation domain contract and metadata codecs | `5b47400` | Character animation domain types, per-state direction requirements, strict manifest and atlas codecs, cross-validation, focused tests, handoff updates. |
| Phase 3A.2 — Asset-backed character animation repository | `3aa9198` (recovered) | Domain repository contract and immutable `CharacterAnimationSet`, `AssetCharacterAnimationRepository` with safe path resolution, deterministic unique-atlas loading, path-aware failures, and fake-source tests. Recovered to use `AssetTextSource` instead of non-existent `FlameSvgRepository`/`CharacterAnimationManifestRepository`/`assertions.dart`. |
| Character assets — Turin animation set | `3f8c49c` | Asset-only commits adding Turin idle/walk/reaction/dialogue sprites and LibreSprite JSON atlases. No code, pubspec, schema or test changes. |
| Documentation baseline | `1ab32ee` | Canonical region decisions and session handoff documentation. |

## Current implementation snapshot

Supported by the working tree after Phase 2D and Phase 2E (committed in
`53e2a42`):

- `EchoesGame` takes an optional `WorldDefinition` (defaulting to the
  development fixture) and derives `worldBounds`, `solidObstacleBounds`, the
  `PlayerCollisionResolver` and the camera clamp from it. It validates the spawn
  in `onLoad` before creating any component, adds `TemporaryBackground`, a
  `TemporaryGroundGrid`, one `SolidObstacle` per definition solid area, a
  `VirtualJoystick` on the camera viewport, and a `PlayerComponent` at the
  definition spawn. Camera zoom remains `2`.
- `WorldDefinition` and its value objects are immutable and validated; its
  `solidAreas` list is unmodifiable. Overlapping solids are allowed; exact
  duplicates are rejected.
- `PlayerSpawnValidator` is pure and validates a concrete body rectangle;
  `EchoesGame` supplies the edges of `PlayerComponent.collisionBody`, so the
  body geometry has one authoritative definition and validation sees the stored
  Float32 values.
- `PlayerComponent` requires an explicit `position`, keeps its visual size and
  collision body separate, and still computes the feet body from world-space
  position and the injected resolver.
- `PlayerCollisionResolver` is unchanged: pure AABB with substeps, scalar-origin
  substeps, scale-aware Float32 clearance and monotonic clamping.
- `CameraClamp`/`CameraBoundsBehavior` are unchanged and still receive the
  engine rectangle derived from the definition.
- `VirtualJoystick`, `PlayerMovement`, `TemporaryGroundGrid` and
  `TemporaryBackground` are unchanged.
- `GameScreen` is a `ConsumerWidget` that watches `worldDefinitionProvider`.
  It renders `LOADING WORLD` while content loads and a
  `WORLD CONTENT FAILED TO LOAD` view with the failure message on content
  failure; neither state constructs a game. On success it builds
  `_WorldGameView` (keyed by world id), which creates exactly one `EchoesGame`
  from the loaded definition, hosts it in `GameWidget`, tracks
  `GameReady`/`GameLoadFailed` for the status indicator, and cancels its event
  subscription on dispose. It still never manipulates Flame components.
- Character animation content is not wired into the application yet: Phase
  3A.2 adds the domain contract and an asset-backed repository only, with no
  provider, asset registration or image loading.
- `lib/app/providers/game_providers.dart` wires the world pipeline:
  `worldDefinitionRepositoryProvider` binds `AssetWorldDefinitionRepository`
  with `RootBundleAssetTextSource`, and `worldDefinitionProvider`
  (`FutureProvider<WorldDefinition>`, automatic retries disabled) loads the
  definition asynchronously. Tests override the repository provider.
- Authored world content comes from
  `assets/maps/development/development_world.json` (schema version 1,
  `solidAreas` collection); it reproduces the development fixture exactly and
  is not Pathmere content.
- `EchoesGame` accepts an optional `WorldDefinition` and still defaults to
  `createDevelopmentWorldDefinition()` for tests and callers that rely on it; it
  has no Riverpod, JSON, asset or repository dependency.
- No real map, tiles, protagonist art, combat, dialogue, quests, inventory,
  audio, persistence or UI-to-engine command channel exist yet. Turin sprites
  are committed but not registered, loaded or rendered.

## Validation results

Executed on 2026-12-03 with Flutter 3.38.5 / Dart 3.10.4 against the committed
Phase 2D tree at `226e1d5`:

| Command | Result |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | 44 files checked, 0 changed (exit 0) |
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | 94 tests passed (exit 0) |

The 56 pre-Phase-2D tests are preserved unchanged and still pass. Phase 2D adds
38 tests:

- `test/unit/world_definition_test.dart` (14): valid construction and geometry
  exposure, spawn on the world edge, unmodifiable solids, overlapping-but-distinct
  solids allowed, empty identity, spawn outside bounds, non-finite spawn,
  duplicate solids, `WorldBounds` non-finite/ non-positive/inverted edges,
  `WorldSolidArea` non-positive and non-finite values, and the development
  fixture's exact `1200 x 900`, origin spawn and three rectangles.
- `test/unit/player_spawn_validator_test.dart` (8, domain rule through the
  double-precision body mirror): clear spawn, body flush with bounds, body
  crossing left/right bounds, body outside bounds while the spawn point is
  inside (x and y), body overlapping a solid, body merely touching a solid edge,
  spawn in a gap between solids, malformed body rectangle.
- `test/unit/player_spawn_geometry_test.dart` (9, real `Vector2` and
  `PlayerComponent.collisionBody`): reviewed horizontal and vertical Float32
  edge cases rejected, fractional edge approached from the right rejected,
  exact touching solid edge and world boundary accepted, world-boundary case
  rejected when only the stored geometry penetrates, body offset applied to the
  stored position, and no pass-through across repeated updates in both
  directions.
- `test/unit/world_geometry_test.dart` (4): bounds adaptation, solid adaptation
  in definition order, unmodifiable engine solid list, and both adapters
  agreeing with the same definition.
- `test/widget/world_definition_game_test.dart` (3): a full boot from a
  non-default 600 x 300 definition with a custom spawn and solid, asserting
  player spawn, camera clamping at the new edge (`x = 100`) and collision
  against the custom solid; an invalid spawn that emits `GameLoadFailed`, adds
  no player, obstacle or background, and surfaces the rethrown `ArgumentError`
  (`tester.takeException()`); and a spawn that only penetrates after Float32
  conversion, rejected end to end.

### Phase 2E.1 validation

Executed on 2026-12-03 after the review corrections (collection key renamed from
`solids` to `solidAreas`; asset decode failures mapped to `ContentFailure`):

| Command | Result |
| --- | --- |
| `dart format lib test` | 51 files checked, 0 changed (exit 0) |
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | 117 tests passed (exit 0) |
| `git diff --check` | Clean (exit 0) |

Phase 2E.1 adds 23 tests: JSON codec (valid decoding, malformed JSON, missing
and mistyped fields, unknown fields, unsupported versions, non-finite numbers,
invalid geometry, duplicate solids, spawn outside bounds), asset text source
(success, missing asset, invalid UTF-8), asset repository (asset-path handling,
failure propagation, malformed content) and JSON fixture equivalence with
`createDevelopmentWorldDefinition()`.

### Phase 2E.2 validation

Final validation executed on 2026-12-03 after the follow-up tests were added:

| Command | Result |
| --- | --- |
| `dart format lib test` | 54 files checked, 0 changed (exit 0) |
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | 124 tests passed (exit 0) |
| `git diff --check` | Clean (exit 0) |

Phase 2E.2 adds 7 tests. Five cover provider loading success and failure
propagation, and `GameScreen` loading, content-error and exact-definition
construction states; `test/widget/game_screen_test.dart` now overrides the
world repository instead of reading the real asset. The two follow-ups are the
engine-startup-failure test in `test/widget/game_screen_content_test.dart`
(invalid spawn renders only `ENGINE FAILED TO START` / `ENGINE FAILED`, never
the content-error view, with no escaped exception) and
`test/widget/game_screen_lifecycle_test.dart` (navigating away detaches the
engine and stops its updates; returning creates exactly one new attached
engine).

No device or emulator build, manual gameplay run, or release build was performed
in this session. Re-run validation after any change.

### Phase 3A.1 validation

Final review validation executed on 2026-12-03 on the complete Phase 3A.1
working tree (uncommitted):

| Command | Result |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | 72 files checked, 0 changed (exit 0) |
| `flutter analyze` | No issues found (exit 0) |
| `flutter test` | 178 tests passed (exit 0) |
| `git diff --check` | Clean (exit 0) |

Phase 3A.1 adds 54 tests: 17 domain-contract, 17 atlas-codec and 20
manifest-codec tests. The pre-existing 124 tests, including the world-definition
codec tests, still pass unchanged.

### Phase 3A.2 validation (recovery)

Final validation executed on 2026-12-03 on the recovered Phase 3A.2 working tree:

| Command | Result |
| --- | --- |
| `dart format --set-exit-if-changed` (3 files) | 3 files formatted (exit 0) |
| `flutter analyze` | No issues found (exit 0) |
| `flutter test test/unit/asset_character_animation_repository_test.dart` | 11 tests passed (exit 0) |
| `flutter test test/unit/asset_backslash_rejection_test.dart` | 4 tests passed (exit 0) |
| `flutter test` | 199 passed, 1 pre-existing failure (exit 1) |
| `git diff --check` | Clean (exit 0) |

Pre-existing failure (not caused by recovery):
`test/unit/character_animation_manifest_json_codec_test.dart` line 553:
"rejects duplicate requirement entries" — expected path `$.bodyStates:` but
actual is `$.requirements.bodyStates:` (test expectation mismatch, codec is correct).

Phase 3A.2 adds 11 repository tests + 4 backslash-regression tests.

Phase 3A.2 adds 16 tests: 11 in
`test/unit/asset_character_animation_repository_test.dart` (success,
deterministic single reads per unique atlas, immutability, missing
manifest/atlas, malformed manifest/atlas, identity mismatch, unsafe ids, unsafe
atlas paths, invalid frame references) and 5 in
`test/unit/character_animation_set_test.dart` (defensive copy, read-only
collections, missing/unreferenced atlas rejection, `atlasFor` failure).

## Known limitations

- The world size, solid areas and player body configuration are temporary
  development values, not Pathmere content. The JSON fixture under
  `assets/maps/development/` reproduces them exactly; no other world content
  exists and no Pathmere geometry has been authored.
- Spawn validation now uses the stored Float32 geometry, so the spawn path
  cannot hand the resolver a body that starts penetrating. The resolver still
  assumes a valid start position and never depenetrates: positions that reach
  it by another route (for example a future restore-from-save feature) must be
  validated the same way before use.
- Definition invariants still throw `ArgumentError` at construction.
  `WorldDefinitionJsonCodec` translates those failures into path-specific
  `ContentFailure`s, and `GameScreen` renders content failures separately from
  engine startup failures. Programmatic construction still throws
  `ArgumentError` directly.
- Collision covers the player feet body only. There is no NPC, enemy,
  projectile or interaction collision.
- Obstacles are axis-aligned rectangles; slopes, curves and non-rectangular
  geometry are not supported. Flame hitboxes remain deferred.
- Obstacle contact is approximately flush, deliberately short of the edge by
  the scale-aware Float32 clearance, rather than mathematically exact contact.
- The camera clamp is rectangular and zoom-aware but does not account for
  camera rotation. The viewfinder anchor is supported by the pure clamp, but
  the game currently uses the default centered anchor.
- All visuals are still temporary and procedural. The committed Turin sprites
  are not bundled, loaded or rendered; protagonist artwork does not exist in the
  repository yet.
- The ground grid is only a visual reference. It has no map data, tiles or
  collision.
- Only the world-movement joystick exists. The combat-dodge joystick, health,
  defeat and combat are not implemented.
- Turin, dialogue, quests, inventory, abilities, progression, puzzles and the
  navigation map are not implemented. Turin exists only as committed art; he has
  no component, spawn contract or follower behaviour, and no such mechanics are
  approved.
- Persistence, audio, connectivity and cloud synchronization are not
  implemented.
- The UI-to-engine command/controller channel is not implemented; only
  engine-to-UI events exist. Load failures are rethrown after `GameLoadFailed`
  is emitted, so `GameWidget`'s error path is reached as well as the event.
- The world definition is loaded once per application scope and cached (the
  provider is not auto-dispose). There is no reload or retry UI; leaving and
  re-entering `GameScreen` reuses the cached result or cached failure.
- A same-ID world-definition refresh is not supported yet. `_WorldGameView` is
  keyed by `ValueKey(world.id)`, so a new definition instance with the same ID
  keeps the already-mounted engine. This is deliberate until a reload feature
  is approved.
- Documentation drift remains outside these phases: `README.md` and
  `AppConstants.phaseLabel` still describe Phase 1, and
  `docs/architecture/overview.md` and `docs/architecture/project_structure.md`
  still describe earlier code states. These were left unchanged deliberately
  because this handoff is the only documentation updated for Phase 2E and the
  character-asset status.

## Proposals and unresolved decisions

**Proposals:** None. Phase 3A.1 is committed in `5b47400`. Phase 3A.2 was
committed in `3aa9198` but was broken (referenced non-existent files). It has
been recovered to use the approved `AssetTextSource` architecture. Recovery
edits are unstaged in the working tree. A commit should only be created when
explicitly requested.

**Review follow-ups:** both required tests are implemented.

1. Screen-level engine-failure widget test: implemented in
   `test/widget/game_screen_content_test.dart`.
2. Navigation-away/back lifecycle widget test: implemented in
   `test/widget/game_screen_lifecycle_test.dart`.
3. Same-ID world-definition refresh remains unsupported; `ValueKey(world.id)`
   is retained deliberately until a reload feature is approved.

**Unresolved / not yet approved:**

- Tiled/tile data, tile size and Pathmere map geometry remain undecided. The
  JSON world-definition pipeline is schema-versioned at 1 and deliberately
  excludes tiles, art and props; do not extend it speculatively.
- The final world size, boundary shape and authored solid-area layout are not
  decided; the definition contract is ready for them.
- The Chapter 1 Story Brief and the Character Design Bible are referenced as
  canonical but are not present in `docs/design/`. This blocks content design,
  not the contract.
- The long-term collision approach (custom resolver versus Flame hitboxes) is
  not decided. Hitboxes were deferred for Phase 2C and remain deferred.
- Puzzle mechanics remain unfinalized by project decision.
- The save model, Drift schema and timing of persistence work are not approved.

## Phase 3A.3.2 character image loading (completed)

Added image-loading architecture on top of `CharacterAnimationSet` without
changing domain contracts, manifests, atlas JSON, PNG files, or pubspec.yaml.

New files:

- `lib/data/services/asset_byte_source.dart` — `AssetByteSource` interface +
  `RootBundleAssetByteSource` (injectable `AssetBundle`, `ByteData` →
  `Uint8List` respecting offset/length, `FlutterError` → `ContentFailure`
  `asset_unavailable`).
- `lib/data/services/image_decoder.dart` — `ImageDecoder` interface +
  `FlutterImageDecoder` (uses `ui.ImageDescriptor.encoded` + `instantiateCodec`
  + `getNextFrame`, explicitly disposing buffer, descriptor and codec in a
  `finally` block; maps `Exception` → `ContentFailure` `image_decode_failed`).
- `lib/data/models/character_image_set.dart` — `CharacterImageSet` owning
  `ui.Image` instances, unmodifiable map, exact-key validation in constructor,
  idempotent `dispose()`, `StateError` after disposal.
- `lib/data/repositories/asset_character_image_repository.dart` —
  `AssetCharacterImageRepository` deriving PNG paths from atlas JSON paths,
  validating dimensions (`image_dimension_mismatch`), wrapping decoder failures
  with PNG-path context, disposing all decoded images on any failure.
- `test/unit/asset_character_image_repository_test.dart` — 12 tests (fake
  byte source + fake decoders: path derivation, missing PNG, undecodable,
  dimension mismatch, partial failure, unmodifiable map, key validation,
  idempotent disposal, use-after-disposal, unique-path decoding).
- `test/unit/character_image_real_assets_test.dart` — 2 integration tests
  (protagonist 6 images, turin 16 images, dimensions match atlas metadata).

Validation: `dart format` 0 changed, `flutter analyze` 0 issues,
`flutter test` 217 passed + 1 pre-existing failure (codec test line 553),
`flutter build apk --debug` succeeded.

## Next recommended task

Phase 3A.2 is recovered and awaiting review; recovery edits are unstaged. The
next step is Phase 3A.3: image availability/decoding and the Flame adapter
boundary, built on `CharacterAnimationSet` without changing the manifest
contract, with Turin still supported through explicit manifest paths
(`walk_down_1.json`, `Dialogue sprites`, `suprised`) and no asset renames. Do
not start Phase 2F, wire Turin as a follower, invent missing animations, register
or restructure the asset pipeline, or add Pathmere content without explicit
approval.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.

## Phase 3A.3.3 Flame character animation adapter (completed)

Added the Flame-facing adapter and resource aggregate on top of the existing
character metadata and decoded image sets. No manifests, atlas JSON, PNG files,
pubspec.yaml, gameplay, providers or UI were changed.

New files:

- `lib/game/characters/flame_character_animation_adapter.dart` —
  `FlameCharacterAnimationAdapter`, a stateless, non-owning factory.
  `buildBodyAnimation`, `buildReaction`, `buildPortrait`.
- `lib/game/characters/character_animation_resources.dart` —
  `CharacterAnimationResources` aggregate.
- `test/unit/flame_character_animation_adapter_test.dart` — 18 tests.
- `test/unit/character_flame_animation_real_assets_test.dart` — 2 integration tests.

Adapter responsibilities:

- Builds `SpriteAnimation` from `CharacterBodyAnimation` preserving manifest
  frame order, atlas frame rectangles, per-frame durations (ms -> seconds) and
  loop flag.
- Builds one-shot (`loop: false`) `SpriteAnimation` from `CharacterReaction`.
- Builds a static `Sprite` from `CharacterPortrait`.
- Reuses the shared `ui.Image` from `CharacterImageSet` without copying,
  rasterizing, decoding or disposing it.
- Validates missing atlas metadata, missing image, missing/blank frame keys,
  empty frame lists and disposed image sets with clear exceptions.

Ownership and disposal contract:

- `CharacterImageSet` remains the actual owner and disposer of decoded images.
- `CharacterAnimationResources` owns the lifecycle at the game boundary and
  delegates disposal to `CharacterImageSet`.
- The adapter and all generated sprites/animations are non-owning.
- Disposal is idempotent; after disposal no new resources may be constructed.
- All components using built resources must be removed before disposal.
- Existing `Sprite` references cannot detect disposal.

Lookup semantics:

- Exact state + facing match returns the matching animation.
- Null-facing requests match only null-facing animations.
- Directional requests never fall back to null-facing animations.
- Missing entries return `null`.
- Duplicate/ambiguous matches throw `StateError`.
- Reactions and portraits resolve deterministically by id.

Tests and validation:

- `dart format` 0 changed.
- `flutter analyze` 0 issues.
- Focused adapter tests: 18 passed.
- Real-asset integration tests: 2 passed.
- Full suite: 237 passed, 1 pre-existing failure (codec test line 553).
- `flutter build apk --debug`: succeeded.

Known issues:

- Pre-existing codec test failure unchanged:
  `test/unit/character_animation_manifest_json_codec_test.dart` line 553,
  expected `$.bodyStates:` vs actual `$.requirements.bodyStates:`.

Next recommended phase:

- Integrate loaded character resources into components/gameplay in a later phase.

## Phase 3A.3.3 ownership encapsulation correction (completed)

- `CharacterAnimationResources.imageSet` and `adapter` are now private (`_imageSet`,
  `_adapter`); the decoded image set can no longer be disposed independently
  through the aggregate.
- `dispose()` remains the single public disposal entry point.
- Tests adjusted to use `resources.imageFor(...)` and verify post-disposal access
  throws `StateError`.
- No animation construction, lookup, asset, domain, or gameplay changes.
