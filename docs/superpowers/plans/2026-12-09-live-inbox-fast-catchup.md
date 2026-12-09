# Live inbox and fast catch-up Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** New bank SMS appear within about 1 s while Fincy is open, and open, resume and a short pull bring in new SMS quickly, with Gmail never holding the screen.

**Architecture:** A `ContentObserver` on the SMS store signals Dart through a Pigeon `FlutterApi` (`FincyEventsApi`); Dart runs an SMS-only incremental read. A cheap `inboxTop()` check skips all work when nothing is new. New rows get a fast per-row classify; the full classify runs about 3 s later, coalesced.

**Tech Stack:** Flutter, Riverpod, Pigeon 27, Kotlin (JUnit), pure-Dart engine `fincy_engine` (Drift).

**Spec:** `docs/superpowers/specs/2026-12-09-live-inbox-fast-catchup-design.md` (decision #134).

## Global Constraints

- Android permission stays `READ_SMS` only. No `RECEIVE_SMS`, no manifest receiver, no WorkManager (#134).
- Signals carry no message data. Nothing logs message text.
- Inbox-change debounce: 400 ms, trailing.
- Gmail on open and resume: at most every 2 minutes (`gmailCatchUpEvery = Duration(minutes: 2)`, key-store key `catch_up_last_gmail`). Long pull unchanged.
- The 30 s SMS gap (`catchUpMinGap`) is removed; `catchUpDoubleStart` (5 s) stays; `pullRefreshCap` (10 s) stays.
- A short pull awaits SMS, notifications and the engine's classify; it never awaits Gmail.
- Full classify after a fast tier: `fullClassifyDelay = Duration(seconds: 3)`, restarted by each fast tier.
- 100% line coverage (app `tool/check_coverage.dart`, engine gate), `flutter analyze --fatal-infos` clean, `dart run tool/gen_contract.dart --check` clean, Kotlin unit tests pass. No device or emulator for tests (`CODING_RULES.md` §4).
- iOS: generated `FincyEventsApi` unused; `inboxTop()` returns nil (already stubbed).

## Already done (Task 0, controller)

- `fincy_engine/lib/src/ports.dart`: `final class SmsTop { int id; int receivedAtMillis; }` and `abstract interface class SmsInboxTop { Future<SmsTop?> top(); }`.
- `mobile/pigeons/platform_contract.dart`: `InboxTopMsg {int id; int receivedAtMillis;}`, host method `@TaskQueue InboxTopMsg? inboxTop()`, `@FlutterApi() abstract class FincyEventsApi { void inboxChanged(); void notificationQueued(); }`. Generated files regenerated.
- Stubs: Kotlin `ContractHost.inboxTop()` returns null (placeholder), Swift `inboxTop()` returns nil, `FakeHostApi.inboxTop()` returns the highest-id row of its inbox.

## Review Focus

1. An SMS that arrives while a catch-up is already running is read by a rerun, never dropped (Task 3 test).
2. Pausing the app during the 400 ms debounce sends no signal afterwards; the resume catch-up covers it (Task 2 test).
3. Inbox `_id` reuse: the top id equals the cursor but its date differs, so the normal catch-up runs (Task 1 test).
4. A new SMS that pairs as a self-transfer with an older row shows both rows as transfer right after the fast tier, before the full tier (Task 1 test).
5. Permission revoked while open: a live signal leads to the permission-missing state once, with no retry loop (Task 3 test).

---

### Task 1: Engine: no-change catch-up and two-tier classify

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/pipeline/history.dart` (runCatchUp, commitPage)
- Modify: `mobile/packages/fincy_engine/lib/src/pipeline/ingest.dart` (`IngestResult` carries the txn id)
- Modify: `mobile/packages/fincy_engine/lib/src/engine.dart` (`_ingestAll`, `classifyIfDirty`, `_startClassify`, `close`, `open`)
- Modify: `mobile/packages/fincy_engine/lib/src/pipeline/classify_all.dart` (extract shared per-row helpers; no behaviour change)
- Create: `mobile/packages/fincy_engine/lib/src/pipeline/classify_new.dart`
- Modify: `mobile/packages/fincy_engine/lib/src/store/database.dart` (cursor name constant `smsCatchupHighAt = 'smsCatchupHighAt'` in the existing `cursors` table; no schema change)
- Test: `test/history_test.dart`, new `test/classify_new_test.dart`, `test/history_benchmark_test.dart`

**Interfaces:**
- Consumes: `SmsInboxTop`, `SmsTop` (ports.dart, Task 0).
- Produces: `FincyEngine.open(..., Duration fullClassifyDelay = const Duration(seconds: 3))`; `Future<void> classifyIfDirty()` (same name, now two-tier); `Future<void> flushClassify()` (runs any pending full classify now; for tests and for the long pull); `IngestResult.txnId` (`int?`, the transaction written or updated).

- [ ] **Step 1: Failing tests for the no-change path** in `history_test.dart` with a new fake `_TopArchive implements SmsArchive, SmsInboxTop` that counts `pageAfter` calls:
  - `catch-up with an unchanged inbox top reads no page and writes nothing`: after one catch-up, a second catch-up makes 0 `pageAfter` calls and no table update events, and does not call classify.
  - `a reused id with a different date runs the full catch-up`: top id == cursor, `receivedAtMillis` differs, so pages are read (`pageAfter` called) and the overlap probe runs.
  - `a new top runs the catch-up and stores the new top's time`: cursor `smsCatchupHighAt` equals the new top's `receivedAtMillis` afterwards.
  - `an archive without SmsInboxTop behaves as before` and `a top() that throws falls back to the normal catch-up`.
- [ ] **Step 2: Run** `cd mobile/packages/fincy_engine && dart test test/history_test.dart` and see them fail.
- [ ] **Step 3: Implement** in `runCatchUp`: when `archive is SmsInboxTop`, read `top()` first (catch errors → normal path); if `top.id == cursor(smsCatchupHigh)` and `top.receivedAtMillis == cursor(smsCatchupHighAt)`, end the run with no reads, writes or classify (emit what an empty catch-up emits today). After a run that completes, read `top()` again and store `smsCatchupHighAt` only when its id equals the stored `smsCatchupHigh`. The overlap probe (#59) is unchanged on the normal path.
- [ ] **Step 4: Run tests, pass. Commit** `feat(engine): catch-up skips all work when the inbox top is unchanged (#134)`.
- [ ] **Step 5: Failing tests for the fast tier** in `test/classify_new_test.dart` (engine opened with `fullClassifyDelay: Duration(hours: 1)` so only the fast tier runs, then compare with a second engine or a forced `reclassify()` on a copy):
  - `a new merchant payment is classified by the fast tier like a full classify` (category, ledger class, mark equal).
  - `a payee rule applies to a new row in the fast tier`.
  - `a new credit pairs with an existing debit of the same amount within 30 min: both rows are transfer after the fast tier` (Review Focus 4).
  - `a shared reference pairs a new row with an older row at any distance`.
  - `an ambiguous or generic-template row is unsure after the fast tier`.
  - `a user decision on the payee carries to the new row`.
  - `the ledger is settled right after the fast tier` (`isSettled()` true, `hasUnclassified()` false).
  - `the full tier runs after fullClassifyDelay and is coalesced`: two ingests 1 s apart with a 3 s delay give one full classify (count via `tableUpdates` on `pattern_candidates` or a test hook), and `flushClassify()` runs it at once.
  - `close() cancels a pending full classify` (no error after close).
  - `paths that need a full classify still run it directly`: `reclassify()`, `setUserName`, a rule change.
- [ ] **Step 6: Implement**: `IngestResult.txnId`; the engine collects new ids in `_newTxnIds` from `_ingestAll` and from history `commitPage` (via its `onChange`, which now receives the id); a flag `_needsFull` is set by every other dirtying path. `classifyIfDirty()`: if `_dirty` and not `_needsFull` and `_newTxnIds` is non-empty → `classifyNew(db, ids, merchants:, templates:, userName:, nowUtc:)`, clear the ids, clear `_dirty`, (re)start the `fullClassifyDelay` timer that calls `reclassify()`; otherwise the existing full path (which also cancels the timer). `classifyNew` (classify_new.dart) loads only: the new rows; transfer candidates (same `amountPaise` and `occurredAt` within `transferPairWindow` of a new row, or the same `reference`), excluding rows the full pass excludes (user transfer decision, exclude, needsReview); their decisions, template ids, ambiguity; stored confirmed patterns; spend counts for the new rows' payee keys (one grouped count query). It runs `findTransfers` over new rows plus candidates and the same `classify()` per row, reusing helpers extracted from `classify_all.dart` (no copies). It writes `txn_classification` for new rows and for candidates whose result changed. It does not touch patterns, groups or the `classifiedAt` cursor, and deletes nothing.
- [ ] **Step 7: Benchmarks** in `history_benchmark_test.dart` (tag `benchmark`): `+5 new rows on a 30,000-row ledger: ingest and fast classify under 20 ms`, `+1 new row on 10,000 under 10 ms` (engine opened with a long `fullClassifyDelay`, ledger pre-classified).
- [ ] **Step 8: Run** `dart test` (whole engine) and the engine coverage gate; `dart test -t benchmark test/history_benchmark_test.dart`; all pass; `dart analyze` clean. Commit `feat(engine): fast per-row classify for new rows, full classify deferred 3 s (#134)`.

### Task 2: Android: inbox watcher, inbox top, live signals

**Files:**
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/inbox/InboxSource.kt`, `ContentResolverInboxSource.kt`, `InboxReader.kt`
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/contract/ContractHost.kt` (replace the placeholder)
- Create: `mobile/android/app/src/main/kotlin/com/fincy/fincy/live/InboxWatcher.kt`, `live/Debounce.kt`, `live/LiveSignals.kt`
- Modify: `MainActivity.kt` (create `FincyEventsApi`, register on `onResume`, unregister on `onPause`), `notify/NotificationIntake.kt` (signal after a successful `queue.add`)
- Test: `mobile/android/app/src/test/kotlin/com/fincy/fincy/` new `DebounceTest.kt`, `LiveSignalsTest.kt`, plus cases in `InboxReaderTest.kt` and `ContractHostTest.kt`

**Interfaces:**
- Consumes: generated `InboxTopMsg`, `FincyEventsApi(binaryMessenger)` with `inboxChanged(callback)`, `notificationQueued(callback)` (Task 0).
- Produces: `InboxSource.top(): InboxTopRow?` (`data`-free class with `id: Long`, `dateMillis: Long`); `InboxReader.top(): InboxTopMsg?`; `ContractHost.inboxTop()`.

- [ ] **Step 1: Failing JUnit tests:**
  - `Debounce` with an injected scheduler (interface `Scheduler { fun schedule(delayMs: Long, task: () -> Unit): Cancel }`): three triggers within 400 ms → one run 400 ms after the last; two bursts 1 s apart → two runs; `cancel()` before the delay → no run (Review Focus 2).
  - `LiveSignals`: no sink attached → calls are dropped; after `attach(sink)` → `inboxChanged()` and `notificationQueued()` reach the sink; after `detach(sink)` → dropped; detaching a different sink leaves the current one.
  - `InboxReader.top()` returns the highest id with its date from a fake source; null for an empty source.
  - `ContractHost.inboxTop()` maps `SecurityException` to `FlutterError("permission-denied")` and does not require the gate policy (reads no text).
- [ ] **Step 2: Run** `cd mobile/android && ./gradlew :app:testDebugUnitTest` and see them fail.
- [ ] **Step 3: Implement.** `ContentResolverInboxSource.top()`: one query on `Telephony.Sms.Inbox.CONTENT_URI`, projection `_id, date`, newest `_id` only (limit 1, following the existing query style). `InboxWatcher(resolver, debounce, onChange)`: `ContentObserver` on `Telephony.Sms.CONTENT_URI` with `notifyForDescendants = true`; `register()` / `unregister()` are idempotent; `unregister()` also cancels a pending debounce. `LiveSignals` is a process-wide `object` holding one `@Volatile` sink. `MainActivity`: in `configureFlutterEngine` create `FincyEventsApi(flutterEngine.dartExecutor.binaryMessenger)` and the watcher (main-looper `Handler` scheduler, 400 ms); `onResume` → register watcher and `LiveSignals.attach`; `onPause` → unregister and detach. The sink posts to the main thread and calls `events.inboxChanged {}` / `events.notificationQueued {}` (Pigeon FlutterApi calls must run on the platform thread; ignore the reply). `NotificationIntake.accept` calls `LiveSignals.notificationQueued()` after a successful add.
- [ ] **Step 4: Run** `./gradlew :app:testDebugUnitTest :app:compileReleaseKotlin`; pass. Commit `feat(android): inbox watcher and live signals while the app is open (#134)`.

### Task 3: App: live path, fast open and pull

**Files:**
- Modify: `mobile/lib/platform/android_bridge.dart` (implements `SmsInboxTop`)
- Create: `mobile/lib/app/live_inbox.dart`
- Modify: `mobile/lib/app/catch_up.dart`, `mobile/lib/app/import_controller.dart`, `mobile/lib/app/notification_ingest.dart`, `mobile/lib/app/import_lifecycle.dart`
- Test: `mobile/test/platform/android_bridge_test.dart` (or the existing bridge test file), new `mobile/test/app/live_inbox_test.dart`, `mobile/test/app/catch_up_test.dart`, `import_controller_test.dart`, `notification_ingest_test.dart`

**Interfaces:**
- Consumes: `FakeHostApi.inboxTop()`, generated Dart `FincyEventsApi` with `static void setUp(FincyEventsApi? api, ...)` (Task 0); engine `classifyIfDirty()` (Task 1, same name as today, so this task does not wait for Task 1).
- Produces: `enum LiveSource { sms, notifications }`; `Future<void> CatchUp.live(LiveSource source)`; `Future<void> ImportController.requestRun()`; `Future<void> NotificationAccess.requestSync()`; `liveInboxProvider`.

- [ ] **Step 1: Failing tests:**
  - Bridge: `top()` returns `SmsTop` from `inboxTop()`; null for an empty inbox; `permission-denied` → `SmsPermissionRevoked`.
  - `ImportController.requestRun()`: when idle it starts a run; called during a run it returns that run's future and causes exactly one more run after it (three calls during a run still give one rerun) (Review Focus 1). Same for `NotificationAccess.requestSync()`.
  - `CatchUp.live(LiveSource.sms)` runs an SMS read only (no notification sync, no Gmail), and does nothing while `SignedOut` or `Locked`.
  - `CatchUp.live` with permission revoked ends in `ImportPermissionMissing` once; a second signal does not loop (Review Focus 5).
  - `auto()` within 30 s of the last run now reads SMS (no 30 s gap); within 5 s of the last start it still only rechecks permission.
  - Gmail on `auto()`: runs when `catch_up_last_gmail` is older than 2 min or missing; skipped when newer; the key is written when it runs.
  - `pull()` completes while a Gmail catch-up is still held (use `_FakeGmail` with a `Completer`), after SMS, notifications and `classifyIfDirty` finish; it still caps at 10 s.
  - `LiveInbox`: `inboxChanged()` → `catchUp.live(sms)`, `notificationQueued()` → `catchUp.live(notifications)`; `ImportLifecycle` calls `FincyEventsApi.setUp(liveInbox)` on Android in `initState` and `FincyEventsApi.setUp(null)` in `dispose` (verify with the platform override used by other tests; iOS does not set up).
- [ ] **Step 2: Run** the named test files with `flutter test` and see them fail.
- [ ] **Step 3: Implement** as the tests state. `requestRun()` uses a `_again` flag checked when a run ends. `catchUpMinGap` and its use are deleted. `auto()` and `now()` start SMS and notifications every time (5 s double-start guard kept) and Gmail only past `gmailCatchUpEvery`. `pull()` awaits `[importController.requestRun(), notificationAccess.requestSync()]`, then `engine.classifyIfDirty()`, all under `pullRefreshCap`; Gmail is started with `unawaited` when allowed (Ready, and outside the 2-min gap). Hard refresh unchanged.
- [ ] **Step 4: Run** `cd mobile && flutter test` (whole suite), `dart run tool/check_coverage.dart`, `flutter analyze --fatal-infos`, `dart run tool/gen_contract.dart --check`; all pass. Commit `feat(app): live inbox while open, fast open and pull that never waits for Gmail (#134)`.

### Task 4: Docs and wrap-up (controller)

**Files:** `docs/ARCHITECTURE.md` (§2 current state, §4: live while open, two-tier classify, no-change path; fix the stale `RECEIVE_SMS` line), `docs/GOOGLE_PLAY_COMPLIANCE.md` (Fincy requests only `READ_SMS` today), `docs/COMMON_FOOTSHOTS.md` (the observer also fires on sent SMS, drafts and OTPs; a Pigeon FlutterApi must be called on the platform thread), `docs/TESTING_CHECKLIST.md` (device check: SMS while open appears within about 1 s; open and pull timings), `docs/STATUS.md`.

- [ ] Update the docs, run the full checks from the repo root (`npm run analyze`, `npm test`), install a release build on the owner's phone, measure with temporary logs (not committed), push, open the PR, merge after CI.
