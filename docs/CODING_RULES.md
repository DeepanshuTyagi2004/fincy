# Fincy — Coding Rules

How to write code in Fincy. Read this before writing or reviewing any code. UI code also follows `UI_RULES.md`. These rules apply to the app (`mobile/`), the engine (`packages/fincy_engine`), native code, and the backend (`backend/`).

Where a rule here conflicts with an approved design in ARCHITECTURE.md or a decision in DECISIONS.md, the design or decision wins. Raise the conflict with the owner rather than working around it.

## 1. Clean, simple code

The goal is code a human can read once and understand, then change safely (`DECISIONS.md` #26).

- **Readable first.** Choose plain names that say what a thing is (`monthlySpend`, not `ms` or `data2`). One function does one thing. If a function needs a comment to explain *what* it does, rename or split it.
- **Boring over clever.** Straightforward loops and conditionals beat dense one-liners, tricks and metaprogramming. A new team member should follow the code without a guide.
- **Short and flat.** Keep functions short and nesting shallow. Return early instead of nesting `if` blocks.
- **Comments explain why, not what.** Comment the reason behind a non-obvious choice, a bank quirk, or a policy constraint. Do not narrate the code.
- **Explicit types.** No `dynamic` (Dart) or `any` (TypeScript) where the type is known.
- **One way to do a thing.** Before adding a helper, check whether one already exists. Do not duplicate logic across files.
- **Errors are handled, never swallowed.** An empty `catch` is a bug. Log enums and counts only, never message text (COMMON_FOOTSHOTS.md, Privacy).

### Ponytail

Use the **ponytail** plugin ("lazy senior dev" mode) when writing code. Before writing anything, stop at the first rung that holds:

1. Does this need to be built at all?
2. Does the language's standard library already do it?
3. Does a native platform feature cover it?
4. Does an installed dependency already solve it?
5. Can it be one line?
6. Only then, write the minimum code that works.

Ponytail rules Fincy follows:

- No abstraction, layer or interface that the design or the task does not call for.
- No new dependency if it can be avoided. A new dependency needs a reason in the PR (and a Play policy check if it is an SDK; see `GOOGLE_PLAY_COMPLIANCE.md` §2.4).
- Deletion over addition. Fewest files that keep the code clear.
- Mark an intentional shortcut with a `ponytail:` comment that names its limit and the upgrade path, for example `// ponytail: linear scan, fine below ~10k rows; index by UPI ID if it grows`.
- Use `ponytail-review` on a change before finishing it, and `ponytail-audit` / `ponytail-debt` to find over-built code.

Ponytail is never lazy about: input validation at trust boundaries, error handling that prevents data loss, security, privacy, accessibility, money correctness, and anything the approved architecture requires (for example the single-writer rule, `RawText`, the engine facade). Those are part of the minimum.

**Testing:** ponytail's own "one small check" testing rule does not apply here. Fincy's testing rules are in §4.

## 2. Both platforms

Fincy launches on Android and iOS together, and every feature works on both (`DECISIONS.md` #30).

- **A feature is done only when it works on both Android and iOS**, shown by its unit and integration tests (§4). Features are not checked by running the app on an emulator, simulator or device.
- **Shared code by default.** Features, UI, business logic and storage are written once in Dart (the app and `packages/fincy_engine`). Platform-specific code exists only where the platforms differ, and stays as thin as possible:
  - **Android:** SMS and notification ingestion (Kotlin, ARCHITECTURE.md §4).
  - **iOS:** the Shortcuts message automation entry point (an App Intent in Swift) (`DECISIONS.md` #31).
  - Both: anything a platform API forces (permissions, widgets, notifications).
- Platform code reaches Dart only through the Pigeon contract (ARCHITECTURE.md §5). No feature logic in Kotlin or Swift.
- **Different inputs, same result.** SMS on Android, Shortcuts automation on iOS, bank statement import and manual entry on both all feed the same engine. Categorisation, analytics, splits and sync behave the same whatever the source.
- When a platform cannot do something (for example, iOS cannot read SMS by itself), say so in the UI and offer that platform's alternative. Never show a feature that silently does nothing.
- Check platform-specific APIs and plugins for support on both platforms before adopting them.

## 3. Backend data

- **PostgreSQL is the default database** (`DECISIONS.md` #27). Money, users, splits, balances and sync need transactions, so they live in PostgreSQL.
- **MongoDB only where needed.** A module uses MongoDB only when document storage is clearly better for that data. Log the choice and the reason in DECISIONS.md before building it.
- **MikroORM for both databases** (`DECISIONS.md` #28). All database access goes through MikroORM. No raw SQL or raw driver calls unless MikroORM cannot express the query; then keep it in the module's repository file with a comment saying why.
- **Every schema change ships with a migration** (MikroORM migrations), and a test that runs it.
- Money is stored as integer paise (`bigint` in PostgreSQL), never a float or decimal-as-float.
- Timestamps are stored in UTC.
- No raw SMS or notification text in any database, ever (`DECISIONS.md` #6).

## 4. Tests

Test coverage is 100%, reached with feature-level tests, without test bloat (`DECISIONS.md` #29).

### Unit and integration tests only

Features are verified with simple unit and integration tests that run on the development machine and in CI (`DECISIONS.md` #32):

- `dart test` / `flutter test` (including widget tests) for the engine and the app,
- Vitest + Supertest for the backend,
- plain JUnit / XCTest unit tests for native Kotlin and Swift code that has logic (for example `IngestGate`, `PendingQueue`, gate-parity fixtures).

Do **not** launch an emulator, simulator or device, or run the app, to test a feature. No end-to-end UI automation (no `integration_test` on a device, no Appium or similar). Real-device checks happen only before a release (TESTING_CHECKLIST.md, "Release QA"). Design code so that tests can reach it without a device: keep logic in pure Dart behind the engine facade, and keep platform code thin.

### What to test

- **Test features and behaviour, not code lines.** A test describes something a user or another module relies on: "a debit SMS becomes a categorised transaction", "a split with a non-user attaches when they join". Coverage comes from exercising features through their public entry points (the engine facade, an HTTP route, a screen).
- **One test file per feature or module**, not one per class or function.
- **No tests for trivial code**: getters, constructors, plain data classes, one-line wrappers, constants. Feature tests cover them as a side effect.
- **No test for every small fix or change.** A bug fix makes the existing feature test fail first (add a case to it), then passes. Add a new test only when no existing feature test can express the behaviour.
- **Keep the specific checks the design requires.** These are feature tests, not bloat: parser fixtures per bank template, reconciliation property tests (order independence, idempotence), the parser fuzz test, architecture tests, the lifecycle registry test, and migration tests (TESTING_CHECKLIST.md).

### What not to do

- No mocking of Fincy's own code. Mock only true external boundaries (network, platform channels, the clock). Use a real in-memory or test database where possible.
- No snapshot or golden tests of large outputs that nobody reads when they change.
- No duplicate tests checking the same behaviour through different paths.
- No tests that assert implementation details (private method calls, call counts) instead of results.

### Coverage

- **100% line coverage** of hand-written Dart (app and engine) and TypeScript (backend), enforced in CI. A drop fails the build.
- **Excluded from coverage:** generated code (Drift, Pigeon, MikroORM metadata), and native Kotlin and Swift. Exclusions are listed in the coverage config, each with a reason (engine: `mobile/packages/fincy_engine/tool/check_coverage.dart`, `_excluded`). Nothing else is excluded to reach 100%.
- Native code stays thin (§2). Its logic has plain unit tests; the rest is glue to platform APIs.
- If a line cannot be reached by any feature test, the line is probably not needed. Delete it rather than writing a test for it.
