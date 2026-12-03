# Session Handoff

Last updated: 2026-12-03
Branch: `main`
Latest commit: `8aef7e7` — `feat(game): add world boundaries and obstacle collision`
Git baseline: the repository was clean at `8aef7e7` before Phase 2D. Phase 2D
changes are currently uncommitted, unstaged and untracked.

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
| `development_world_definition.dart` | The single temporary development fixture (`createDevelopmentWorldDefinition()`). |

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
  existing `GameLoadFailed` event and rethrows. There is no asynchronous loading
  architecture.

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
dimensions, map geometry, obstacle designs or gameplay decisions. They now live
only in `createDevelopmentWorldDefinition()`.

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
| Phase 2D — World definition and validated spawn | uncommitted | Domain world contract, pure spawn validator, single development fixture, engine geometry adapter, spawn-driven player start, tests. |
| Documentation baseline | `1ab32ee` | Canonical region decisions and session handoff documentation. |

## Current implementation snapshot

Supported by the working tree after Phase 2D:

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
- `GameScreen` is unchanged and does not manipulate Flame components.
- No real map, tiles, character assets, combat, dialogue, quests, inventory,
  audio, persistence or UI-to-engine command channel exist yet.

## Validation results

Executed on 2026-12-03 with Flutter 3.38.5 / Dart 3.10.4 against the Phase 2D
working tree:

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

No device or emulator build, manual gameplay run, or release build was performed
in this session. Re-run validation after any change.

## Known limitations

- The world size, solid areas and player body configuration are temporary
  development values in `createDevelopmentWorldDefinition()`, not Pathmere
  content. The definition is format-independent but no authored data can load
  into it yet.
- Spawn validation now uses the stored Float32 geometry, so the spawn path
  cannot hand the resolver a body that starts penetrating. The resolver still
  assumes a valid start position and never depenetrates: positions that reach
  it by another route (for example a future restore-from-save feature) must be
  validated the same way before use.
- Definition invariants throw `ArgumentError` at construction rather than
  producing an `AppFailure`, because no content is loaded yet. When JSON/Tiled
  loading is added, the loader must translate malformed content into
  `ContentFailure` and the load path into `GameLoadFailed`.
- Collision covers the player feet body only. There is no NPC, enemy,
  projectile or interaction collision.
- Obstacles are axis-aligned rectangles; slopes, curves and non-rectangular
  geometry are not supported. Flame hitboxes remain deferred.
- Obstacle contact is approximately flush, deliberately short of the edge by
  the scale-aware Float32 clearance, rather than mathematically exact contact.
- The camera clamp is rectangular and zoom-aware but does not account for
  camera rotation. The viewfinder anchor is supported by the pure clamp, but
  the game currently uses the default centered anchor.
- All visuals are temporary and procedural; no approved art assets are wired.
- The ground grid is only a visual reference. It has no map data, tiles or
  collision.
- Only the world-movement joystick exists. The combat-dodge joystick, health,
  defeat and combat are not implemented.
- Turin, dialogue, quests, inventory, abilities, progression, puzzles and the
  navigation map are not implemented.
- Persistence, audio, connectivity and cloud synchronization are not
  implemented.
- The UI-to-engine command/controller channel is not implemented; only
  engine-to-UI events exist. Load failures are rethrown after `GameLoadFailed`
  is emitted, so `GameWidget`'s error path is reached as well as the event.
- Documentation drift remains outside this phase: `README.md` and
  `AppConstants.phaseLabel` still describe Phase 1, and
  `docs/architecture/overview.md` and `docs/architecture/project_structure.md`
  still describe earlier code states. These were left unchanged deliberately
  because Phase 2D's documentation scope is this handoff.

## Proposals and unresolved decisions

**Proposals:** Phase 2D is implemented but not committed. Review the diff, run
the validation commands again, and commit it if approved.

**Unresolved / not yet approved:**

- Real Pathmere map format (Tiled/JSON), tile data, tile size and art assets are
  not finalized, so no loader should be written yet.
- The final world size, boundary shape and authored solid-area layout are not
  decided; the definition contract is ready for them.
- The Chapter 1 Story Brief and the Character Design Bible are referenced as
  canonical but are not present in `docs/design/`. This blocks content design,
  not the contract.
- The long-term collision approach (custom resolver versus Flame hitboxes) is
  not decided. Hitboxes were deferred for Phase 2C and remain deferred.
- Puzzle mechanics remain unfinalized by project decision.
- The save model, Drift schema and timing of persistence work are not approved.

## Next recommended task

Review and commit the uncommitted Phase 2D changes. The next implementation
phase should introduce authored map data behind the approved `WorldDefinition`
contract only after the map format is decided, converting loader failures into
`ContentFailure`. Do not start combat, real map content, character assets or
persistence without explicit approval.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.
