# Development Guidelines

These rules apply to every phase of Echoes of Logic. When a rule and an
approved design decision conflict, the approved decision wins; raise the
conflict instead of silently refactoring.

## Language and formatting

- Dart 3 language features are allowed (`sealed`, `final class`, records,
  pattern matching).
- Format with `dart format .` before committing. Do not hand-format.
- `flutter analyze` must report zero issues. Do not merge warnings.
- Use `flutter_lints` plus the project rules in `analysis_options.yaml`
  (single quotes, explicit return types, no `print`, ordered directives).
- Use `const` constructors wherever possible.
- Never hardcode secrets, API keys or absolute asset paths.

## Naming conventions

| Element | Convention | Example |
| --- | --- | --- |
| Files and folders | `snake_case` | `game_event_bus.dart` |
| Types, extensions | `UpperCamelCase` | `EchoesGame`, `GameReady` |
| Methods, variables, params | `lowerCamelCase` | `emit`, `eventBus` |
| Constants | `lowerCamelCase` | `AppConstants.appName` |
| Private members | leading underscore | `_controller` |
| Boolean names | `is`/`has`/`can` prefix | `isReady`, `canSync` |
| Providers | `<thing>Provider` | `gameEventBusProvider` |
| Screens | `<Name>Screen` | `HomeScreen` |
| Failures | `<Category>Failure` | `StorageFailure` |

- No abbreviations that are not already domain vocabulary.
- Name files after their primary type; one public type per file.
- Route paths and names live in `AppRoutes`, never as string literals at call
  sites.

## File and folder organisation

- Place code by feature first, then by layer. Shared infrastructure goes in
  `lib/core`, `lib/data`, `lib/services` or `lib/ui` only when it is genuinely
  shared.
- A feature's internals are private to that feature. Expose only domain
  contracts and providers from `features/<feature>/`.
- Do not create "misc", "helpers" or "managers" dumping grounds.
- Empty folders keep a `.gitkeep`; do not add empty Dart files to fill the
  tree.
- Add a file only when it has a real responsibility in the current phase.

## Architecture boundaries

- Flutter widgets must not implement game mechanics.
- Flame components must not access databases, repositories or Flutter widgets.
- Domain code must not import Flutter, Flame, Drift or HTTP packages.
- UI must not reach into Flame components; use `GameEventBus` and the future
  command/controller layer.
- `core` depends on nothing in the project except itself.
- No circular imports between features. If two features need each other's
  data, extract the shared contract into `core`/domain and depend on that.
- No global mutable singletons. Use Riverpod providers for application scope
  and constructor injection elsewhere.

## State management

- Riverpod is the only application-level state mechanism.
- Use `ConsumerWidget`/`ConsumerStatefulWidget`; read with `ref.watch` during
  build and `ref.read` in callbacks/`initState`.
- UI state exposed as `AsyncValue` must render loading, error and data states.
- Screen-scoped providers should be disposed with the screen. Long-lived
  services belong in the application scope.
- Keep game simulation state inside the Flame game; Riverpod mirrors only the
  state the UI needs.

## Error handling

- Expected failures use the sealed `AppFailure` hierarchy in
  `lib/core/errors/app_failure.dart`.
- Map infrastructure exceptions (Dio, Drift, file system) to failures at the
  data/service boundary. Do not leak package-specific exceptions upward.
- Never swallow errors silently. Log through the project logger once it
  exists; until then, surface failures to the caller or the UI error state.
- Validation failures carry `fieldErrors` so forms can highlight fields.
- Do not use exceptions for control flow in domain logic; return explicit
  results for expected outcomes.
- `catch (Object error, StackTrace stackTrace)` is acceptable only at a
  boundary that converts to a failure and records the stack trace.

## Dependency injection

- Construct dependencies at the composition root (`main.dart`, `app/`).
- Inject through constructors for pure Dart/game classes; use Riverpod
  providers for widgets and cross-cutting services.
- Depend on interfaces/contracts, not implementations. A screen depends on an
  abstract repository or a provider, never on a Drift DAO.
- Tests replace dependencies via provider overrides or fake implementations;
  production code must not contain test-only branches.

## Class and function size

- Aim for widgets under ~150 lines and classes under ~300 lines. Split by
  responsibility, not randomly.
- Extract private widgets from large `build` methods rather than adding
  helper methods that return widgets without a state boundary.
- Keep `build` free of business logic, I/O and side effects.
- Avoid deep widget nesting; prefer small named widgets.
- No "GameManager"/"AppManager" classes. Name classes for the single job they
  do (`SaveRepository`, `GameEventBus`).

## Abstractions

- Do not add an interface until there is a second implementation, a test seam
  or a real boundary (persistence, network, platform).
- Do not create use cases that only forward a repository call; call the
  repository from the provider until real orchestration exists.
- Prefer composition over inheritance, except where a framework requires it
  (Flame components, Drift tables).
- Premature packages, code generation and feature flags are prohibited; add
  them with the feature that needs them.

## Flame-specific rules

- One root `EchoesGame`; systems are components or services attached to it.
- Input is read through adapters in `lib/game/input/`, not scattered in
  components.
- Components that need domain decisions receive the contract through the
  constructor.
- Never call `FlutterSecureStorage`, Drift or HTTP from a component.
- Keep `update()` deterministic and free of layout/rendering work.
- Dispose controllers, subscriptions and tickers in `onRemove`.

## Testing expectations

- Every domain rule and mapper gets unit tests.
- Every screen/widget gets at least one widget test covering its primary
  state; new async screens cover loading, error, empty and data.
- Bug fixes include a regression test.
- Tests must not perform real network, database or secure-storage access; use
  fakes, in-memory implementations and `setMockInitialValues`.
- Use `Key`s or semantic finders; avoid fragile text/position selection for
  interactive elements.
- Fix the surface size and locale when layout matters; cover RTL for at least
  one screen once Arabic localisation is introduced.
- Run `flutter test --coverage` locally; CI runs `flutter analyze` and
  `flutter test`.
- Add integration tests only for critical flows; do not duplicate widget
  coverage.

## Commits and reviews

- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `chore:`).
- Keep commits scoped to one concern; do not mix refactors with features.
- A change is ready when `dart format`, `flutter analyze` and `flutter test`
  pass and the relevant docs are updated.
- Update `docs/architecture/` when a boundary or dependency rule changes.
