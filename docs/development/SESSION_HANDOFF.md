# Session Handoff

Last updated: 2026-12-03
Branch: `main`
Latest commit: `356f1d2` — `feat(game): add player movement and virtual joystick`
Git baseline: the repository was clean at `356f1d2` before this handoff document was added. This handoff file is currently untracked.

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

The reported latest commit matches the repository: `356f1d2`.

## Current implementation snapshot

Supported by the files at `356f1d2`:

- `EchoesGame` is the single root `FlameGame`. It adds `TemporaryBackground`,
  a `TemporaryGroundGrid`, a `VirtualJoystick` on the camera viewport, and a
  `PlayerComponent`. It sets camera zoom to `2` and follows the player.
- `PlayerComponent` is a placeholder actor drawn procedurally. Its transform is
  updated using a `PlayerMovement` instance and an injected input callback.
- `PlayerMovement` is pure Dart movement maths: configurable speed, analog
  input, diagonal normalisation and no input mutation.
- `VirtualJoystick` extends Flame's `JoystickComponent` and reports a relative
  direction. It does not move the player directly.
- `TemporaryGroundGrid` is a procedural reference grid, not a map.
- `GameScreen` hosts `GameWidget`, subscribes to the event bus, and shows
  starting, ready and failed states. It does not manipulate Flame components.
- `GameEventBus` carries engine events to the UI.
- No real map, tiles, character assets, collision, combat, dialogue, quests,
  inventory, audio or persistence exist yet.

## Validation results

Executed on 2026-12-03 against `356f1d2` with Flutter 3.38.5 / Dart 3.10.4:

| Command | Result |
| --- | --- |
| `dart format --output=none --set-exit-if-changed lib test` | 26 files checked, 0 changed |
| `flutter analyze` | No issues found |
| `flutter test` | 13 tests passed |

No device or emulator build, manual gameplay run, or release build was performed
in this session. Re-run validation after any change.

## Known limitations

- All visuals are temporary and procedural; no approved art assets are wired.
- The ground grid is only a visual reference. It has no map data, tiles, world
  bounds or collision.
- There is no solid-obstacle collision and no world-boundary enforcement.
- The camera follows the player at a fixed zoom with no bounds or dead zone.
- Only the world-movement joystick exists. The combat-dodge joystick, health,
  defeat and combat are not implemented.
- Turin, dialogue, quests, inventory, abilities, progression, puzzles and the
  navigation map are not implemented.
- Persistence, audio, connectivity and cloud synchronization are not
  implemented.
- The UI-to-engine command/controller channel is not implemented; only
  engine-to-UI events exist.
- Documentation drift exists: `README.md` and
  `AppConstants.phaseLabel` still describe Phase 1, `docs/architecture/overview.md`
  says only the Phase 1 shell exists, and
  `docs/architecture/project_structure.md` lists an outdated test set. These are
  documentation issues to fix deliberately, not evidence of a different code
  state.

## Proposals and unresolved decisions

**Proposals:** none approved in this handoff. The Phase 2C scope below is a
planned scope from the development history, not an approved implementation
design. Any specific collision, boundary, camera or component design still
needs review before implementation.

**Unresolved / not yet approved:**

- The collision approach for solid obstacles (for example Flame's collision
  system versus a custom approach) is not decided.
- The authoritative world size and boundary shape are not decided. The current
  `2400 × 2400` temporary grid is a visual placeholder, not an approved world
  size.
- Whether Phase 2C reuses the temporary grid as a boundary source is not
  decided.
- Real Pathmere map format, tile data and art assets are not finalized.
- Puzzle mechanics remain unfinalized by project decision.
- The save model, Drift schema and timing of persistence work are not approved.

## Next planned phase

**Phase 2C — World boundaries and basic solid-obstacle collision.** Planned
coverage is limited to constraining player movement within world boundaries and
basic collision against solid obstacles. It has not started.

Phase 2C must not expand into combat, real map content, character assets,
persistence or other later systems without explicit approval. Implement only
the requested scope, inspect existing code first, add focused tests, and run
formatting, analysis and tests before reporting completion.

## Session close-out rules

- Do not create a commit or push unless explicitly requested.
- Do not modify unrelated files.
- Report blockers or architecture conflicts before making major changes.
- Stop when the requested scope is complete and await review.
