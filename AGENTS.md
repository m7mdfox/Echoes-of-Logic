# Echoes of Logic — Agent Instructions

## 1. Project Identity

Echoes of Logic is a 2D top-down pixel-art RPG built with Flutter and Flame.

- Language: Dart
- Framework: Flutter
- Game engine: Flame
- Target: Android and iOS phones and tablets
- Orientation: Landscape
- Art direction: Mysterious fantasy pixel art

Read `docs/architecture/overview.md` when architectural context is needed.

## 2. Approved Technology Stack

- Flutter and Dart
- Flame
- Riverpod
- GoRouter
- Future local persistence: Drift and SQLite
- JSON for game content

Do not introduce new dependencies without technical justification.

## 3. Architecture Rules

- Keep Flutter UI separate from game mechanics.
- Keep domain logic independent of Flutter widgets and Flame components.
- Never access databases directly from Flame components or UI widgets.
- Use repository abstractions for data access.
- Use dependency injection instead of unnecessary global singletons.
- Avoid circular dependencies and oversized classes.
- Keep features modular.
- Separate commands (requests to perform actions) from events (notifications that actions occurred).
- Do not allow Flutter widgets to manipulate internal Flame components directly.
- Keep the game playable offline.

## 4. Approved Gameplay Decisions

### Game and controls
- Top-down perspective.
- Landscape orientation.
- Virtual joystick for world movement.
- Virtual joystick for combat dodging.
- Player defeat occurs when health reaches zero.

### Characters
- The protagonist uses the supplied blue sprite's original outfit and visual identity as the design foundation.
- The protagonist's appearance is customizable.
- The wrist device is the planned signature artifact.
- Turin is a separate, friendly companion who follows the protagonist.
- Turin's scarf is his signature accessory.

Do not redesign approved character identities without permission.

### Game world
- Pathmere is the initial region used for development.
- Canonical region structure:
  - Order Kingdom — algorithms and computational thinking.
  - Logic Palace — logic and decision making.
  - Cycle Forest — loops and repetition.
  - Creation Factory — functions, variables, and data.
- The Chapter 1 Story Brief is the canonical source for these region names and educational themes. The conflicting region structure in the project report is superseded.
- The world and final character assets must follow the approved Character Design Bible.

### Gameplay systems
- Items are selected from inventory and consumed to apply their configured effects.
- Quests are obtained through dialogue.
- Puzzle mechanics are not finalized.
- Do not invent unapproved gameplay mechanics.

### Persistence
- Offline-first gameplay is required.
- Local persistence is the primary gameplay save mechanism.
- Cloud synchronization is a future feature.

## 5. Development Rules

Before implementing a task:

1. Read this file.
2. Inspect only the relevant source files and documentation.
3. Understand the existing implementation before changing it.
4. Follow the approved architecture.
5. Implement only the requested scope.

During implementation:

- Prefer simple, maintainable solutions.
- Avoid unnecessary abstractions.
- Do not duplicate existing functionality.
- Do not silently modify unrelated files.
- Add focused tests for new behavior.
- Run formatting, analysis, and relevant tests.

Never claim a test or build passed unless it was actually executed.

## 6. Context Management

Context efficiency is important.

- Do not repeatedly read the entire repository.
- Do not reload all available skills.
- Load skills only when relevant to the current task.
- Read supporting documentation only when needed.
- Avoid repeating project background already documented here.
- Keep implementation tasks small and focused.
- Keep final reports concise.
- Do not implement future phases prematurely.

If context becomes crowded, produce a concise handoff summary and recommend a fresh session.

## 7. Git Rules

- Use Conventional Commits.
- Never overwrite or discard user changes.
- Do not push to remote repositories without explicit permission.
- Commit only after the requested scope passes validation.
- Do not combine unrelated changes into one commit.

## 8. Task Boundaries

- Follow the exact scope of each implementation prompt.
- Do not start the next phase automatically.
- Do not change approved architecture without explaining the reason.
- Report blockers and architectural conflicts before making major changes.
- Stop when the requested task is complete and await further instructions.