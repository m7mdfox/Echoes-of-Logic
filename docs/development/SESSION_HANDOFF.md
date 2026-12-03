# Session Handoff

Last updated: 2026-12-03
Branch: `main`
Latest commit: `1ab32ee` — `docs: record canonical regions and session handoff`
Game implementation baseline: `356f1d2` — `feat(game): add player movement and virtual joystick`
Git baseline: the repository was clean at `1ab32ee` before Phase 2C. Phase 2C
changes are currently uncommitted and unstaged.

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

## Phase 2C approved temporary configuration

These are temporary development values, not final Pathmere content, world
dimensions, map geometry, obstacle designs or gameplay decisions.

- Playable world: `1200 x 900` world units, centered at `(0, 0)`.
- Player visual size: existing `30 x 42`.
- Player collision body: `18 x 12`, centered `(0, 15)` from the visual center
  so it sits around the feet.
- Solid obstacles: exactly three temporary axis-aligned rectangles, defined in
  `lib/game/world/solid_obstacle.dart`.
- Collision: pure axis-separated AABB resolution with substeps for large
  movement deltas.
- Camera: custom zoom-aware clamp; when the visible world is smaller than the
  viewport, the camera centers on the world.
- Joystick: remains under `camera.viewport` and keeps its existing input
  behaviour.
- Flame hitboxes are deliberately deferred.

The existing `2400 x 2400` ground grid remains visual-only and does not define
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
| Phase 2C — World boundaries and solid-obstacle collision | uncommitted | Temporary `1200 x 900` world, three solid obstacle placeholders, pure AABB collision with substeps, zoom-aware camera clamp, tests. |
| Documentation baseline | `1ab32ee` | Canonical region decisions and session handoff documentation. |

## Current implementation snapshot

Supported by the working tree after Phase 2C:

- `EchoesGame` is the single root `FlameGame`. It adds `TemporaryBackground`,
  a `TemporaryGroundGrid`, three `SolidObstacle` placeholders, a
  `VirtualJoystick` on the camera viewport, and a `PlayerComponent`. It sets
  camera zoom to `2`, follows the player and adds `CameraBoundsBehavior` to the
  viewfinder.
- `WorldBounds` (`lib/game/world/world_bounds.dart`) is immutable, validated
  playable-world configuration centered on the origin. It is the authoritative
  source of playable dimensions.
- `PlayerCollisionResolver` (`lib/game/collision/`) is pure AABB collision
  logic. It takes a world-space body rectangle, a displacement and immutable
  obstacle rectangles; it does not depend on `SolidObstacle` or rendering.
  Intermediate substeps track scalar origin coordinates and reuse the original
  body width and height, so contact state is not lost to floating-point drift
  in reconstructed rectangle edges.
- `PlayerComponent` keeps its visual size and collision body separate. It
  computes its feet body from world-space position and injects the resolver
  through its constructor.
- `PlayerMovement` remains pure movement maths; Phase 2C did not add collision
  or world-boundary responsibilities to it.
- `CameraClamp` and `CameraBoundsBehavior` (`lib/game/camera/`) calculate the
  visible world size from viewport size and zoom, then clamp after the follow
  behaviour. They do not rely on Flame's `considerViewport` bounds.
- `SolidObstacle` renders its immutable `Rect`; collision uses the same data
  collection, keeping geometry separate from rendering.
- `VirtualJoystick` is unchanged and remains a viewport-space component.
- `GameScreen` still hosts `GameWidget`, subscribes to the event bus and shows
  starting, ready and failed states. It does not manipulate Flame components.
- No real map, tiles, character assets, combat, dialogue, quests, inventory,
  audio or persistence exist yet.

## Validation results

Executed on 2026-12-03 with Flutter 3.38.5 / Dart 3.10.4 against the Phase 2C
working tree:

| Command | Result |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | 32 files checked, 0 changed |
| `flutter analyze` | No issues found |
| `flutter test` | 56 tests passed |

Phase 2C adds focused unit tests for movement, all four boundaries, obstacle
collision from four directions, diagonal blocking and sliding, corners,
multiple obstacles, zero movement, large-delta tunnelling protection, invalid
configuration, camera edge clamping, small-world centering and zoom-aware
calculations. Widget tests cover mounting, player bounds, obstacle stopping,
camera follow/clamp and joystick viewport placement.

### Phase 2C collision precision correction

`PlayerCollisionResolver` preserves the collision body's original width and
height for every substep and tracks the current origin as scalar left/top
coordinates, rebuilding intermediate geometry with
`Rect.fromLTWH(left, top, width, height)`. A documented `1e-9` tolerance only
recognises contact at or within that tiny overlap; it does not correct a larger
penetration.

Flame's `Vector2` stores its components in a `Float32List`. The resolver's
internal doubles therefore cross two round-to-nearest Float32 boundaries: the
returned displacement is rounded, then the player position is rounded when
`PlayerComponent` applies `position.add(resolvedDelta)`. A displacement that
was mathematically flush could land inside an obstacle by roughly one Float32
quantum. In the reviewed scenario the old returned displacement
`52.38233947753906` left the reviewed double-precision body `8.46e-7` inside;
the actual Float32 body-reconstruction path can leave up to about `6.1e-6`
penetration at a fractional edge such as `obstacle.left = 180.1`. The next
call then failed the `1e-9` contact check and allowed the body through.

Obstacle contacts are now snapped to an outward, scale-aware clearance instead
of exact flush contact:

`2 * 2^-24 * (coordinateScale + |axisDelta| + 1)`

where `coordinateScale` bounds the world/body coordinate magnitude for that
axis. The factor of two covers both Float32 conversions, and the unit floor
keeps the gap positive near the origin. For the current `1200 x 900` world and
realistic frame displacements the gap is below `1e-3` world units; at larger
coordinates it grows with the Float32 quantum rather than becoming unsound.

The crossing threshold on every directional branch also includes that
clearance. A substep whose double-precision target reaches the edge, or stops
anywhere inside the clearance band short of it, is snapped to the outward
plane. This covers targets that would otherwise round inside when the returned
displacement and player position pass through Float32. The existing monotonic
clamp prevents a blocked substep from reversing the requested direction. The
player therefore stops approximately flush and just outside the obstacle, not
exactly flush; no exact-flush claim is made.

Perpendicular overlap checks (`_overlapsVertically` and `_overlapsHorizontally`)
also account for Float32 rounding during diagonal corner approaches. Previously,
exact double-precision overlap checks allowed X to advance into an obstacle's
Float32 clearance band while still outside the obstacle vertically (e.g.
`obstacle = Rect.fromLTWH(180.1, 120, 90, 150)`, `position = Vector2(170.0, 98.0)`,
`delta = Vector2(1.0999999046325684, 4.0)`), then let Y enter the vertical span
because X was still `9.5e-8` short of `obstacle.left`, after which Float32
addition rounded the body `6.1e-6` inside the obstacle. Each perpendicular
overlap check now extends the body's reach by `0.75 * clearance` only in the
direction of non-zero cumulative displacement on that perpendicular axis
(`appliedX` or `appliedY`). Because `0.5 * clearance` bounds the Float32
roundoff and snapped walls sit `1.0 * clearance` outside the obstacle, `0.75 *
clearance` catches Float32 corner rounding across single and multi-substep
diagonal approaches while allowing legitimate wall and corner sliding without
false blocking.

Tests now cover the exact reviewed body and delta, the reviewed scenario
through repeated Float32 position updates and body reconstruction, a
fractional `obstacle.left = 180.1` edge over repeated updates, a one-frame free
step whose double target stops `9.5e-8` short of that edge and previously
rounded `6.1e-6` inside before the threshold change, the exact reported diagonal
corner reproduction and mirrored four-corner approaches (single- and
multi-substep) exercised through `PlayerComponent.update`, legitimate corner and
seam sliding, strict non-penetration, large negative movement and the original
repeated-substep flush test. The corner test now asserts the documented
clearance-short stop rather than exact flush contact. The previous regression
test is preserved and tightened: its `Float32` displacement must now be smaller
than the old `52.38233947753906`, and the translated body must be strictly
outside the obstacle. This correction is uncommitted and Phase 2C is not
approved or committed.

No device or emulator build, manual gameplay run, or release build was performed
in this session. Re-run validation after any change.

## Known limitations

- The world size, obstacle rectangles and player body configuration are
  temporary development values, not Pathmere content.
- Collision covers the player feet body only. There is no NPC, enemy, projectile
  or interaction collision.
- Obstacles are axis-aligned rectangles; slopes, curves and non-rectangular
  geometry are not supported.
- Obstacle contact is approximately flush, deliberately short of the edge by
  the scale-aware Float32 clearance, rather than mathematically exact contact.
- The resolver assumes the body starts in a valid position and does not correct
  an existing overlap. An overlap larger than the `1e-9` contact tolerance also
  fails the "body is outside" precondition, so normal contact detection is
  disabled and the body can pass through. Spawn positions and restored saved
  positions must be validated to be inside the world and outside every solid
  obstacle before they are used. Arbitrary pre-existing overlap is not resolved
  automatically. A body larger than the world is centered deterministically
  instead.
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
  engine-to-UI events exist.
- Documentation drift remains: `README.md` and `AppConstants.phaseLabel` still
  describe Phase 1, `docs/architecture/overview.md` says only the Phase 1 shell
  exists, and `docs/architecture/project_structure.md` lists an outdated test
  set. These are documentation issues to fix deliberately, not evidence of a
  different code state.

## Proposals and unresolved decisions

**Proposals:** Phase 2C is implemented but not committed. Review and commit it
before starting another phase.

**Unresolved / not yet approved:**

- Real Pathmere map format, tile data and art assets are not finalized.
- The long-term collision approach (custom resolver versus Flame hitboxes) is
  not decided. Hitboxes were deferred for this phase.
- The final world size, boundary shape and authored obstacle layout are not
  decided.
- Puzzle mechanics remain unfinalized by project decision.
- The save model, Drift schema and timing of persistence work are not approved.

## Next recommended task

Review the uncommitted Phase 2C changes, run the validation commands again, and
commit them if approved. The next implementation phase should replace the
temporary world and obstacle placeholders with authored map data only after that
format is approved. Do not start combat, real map content, character assets or
persistence without explicit approval.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.
