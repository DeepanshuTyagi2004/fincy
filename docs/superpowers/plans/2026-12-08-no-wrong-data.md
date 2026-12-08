# Never show wrong data (#95) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No screen shows a number that is wrong: on-device totals are never shown while they are unsettled, on-device numbers never wait on the backend, and backend numbers show an explicit offline or unreachable state instead of a stale, zero or made-up value.

**Architecture:** The engine exposes whether the ledger is settled (no history run in progress and no unclassified transaction) and always classifies at the end of a run, even a cancelled or failed one. The app gates every on-device total on that signal. `ApiClient` tells "no internet" from "server failed", and one shared state widget shows each. Screens that mix on-device and backend data render the on-device part on its own.

**Tech Stack:** Flutter, Riverpod 3, Drift (engine), gen-l10n.

**Spec:** `docs/DECISIONS.md` #95. Evidence: `docs/research/2026-12-08-wrong-data-audit/audit-import.md` (root cause, reproduced) and `docs/research/2026-12-08-wrong-data-audit/audit-screens.md` (screen audit). Root cause of the owner's ₹17,000 → ₹7,993: during an import every debit counts at its raw class (`ingest.dart:232` stores `spend`; `effectiveClassOf(txn, null)` falls back to it, `database.dart:26-27`); `classifyAll` runs only at the end of a run (`history.dart:232/247/279`) and not at all when a run is cancelled or fails; `_classifiedChecked` stays true (`engine.dart:176-186`).

## Global Constraints

- Coverage 100% on app `lib/` and on the engine; `npm run analyze` clean; `dart run tool/gen_contract.dart --check` clean.
- No emulator, simulator, device or app launch. Widget tests use the repo's `shellTest` helper and harnesses.
- Copy (`app_en.arb`): plain and short. Shared strings (Task 2 adds them, others reuse): `stateReadingTitle` "Reading your messages", `stateReadingMessage` "Totals appear when Fincy has read them all.", `stateOfflineTitle` "No internet", `stateOfflineMessage` "Connect to the internet and try again.", `stateUnreachableTitle` "Can't reach Fincy", `stateUnreachableMessage` "Fincy's servers aren't answering. Try again in a little while.", `stateRetry` "Try again". Reuse existing keys where they already say the same thing.
- Security rules stay: entitlement token is verified on the phone, owner-checked, offline grace 72 h judged against the backend high-water time (`SECURITY.md` §4). Do not widen the grace.
- Do not change the Drift schema. Do not edit old `DECISIONS.md` rows.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A cancelled or failed backfill/catch-up/rescan leaves no transaction unclassified (Task 1 test).
2. A user with thousands of SMS mid-backfill sees "Reading your messages" on every total, never a raw-class figure; the screen switches to the real total by itself when the run ends (Task 3 test).
3. Offline cold start for a Premium user within the grace shows Premium at once, not Free (Task 2 test).
4. Profile and Splits show their on-device parts with the network off (Tasks 4, 5 tests).
5. A 500 or a timeout is not shown as "No internet", and "No internet" is not shown when the phone is online but the server fails (Task 2 test).

---

## Wave 1 (parallel)

### Task 1: Engine — settled signal and classify at the end of every run

**Files:** `mobile/packages/fincy_engine/lib/src/engine.dart`, `lib/src/pipeline/history.dart`, `lib/src/models/*.dart` (or wherever `MonthSummary` lives), tests under `test/`.

**Produces:**
- `Stream<bool> watchSettled()` on `FincyEngine`: emits `true` when no history run (`backfill`, `catchUp`, `rescan`) is in progress and no transaction lacks a classification row; re-emits on every change (run start/end, ledger change). Distinct values only.
- `Future<bool> isSettled()`.
- `MonthSummary.settled` (bool) set the same way at the time it is computed.

- [ ] **Step 1: Failing tests** (`test/settled_test.dart`): (a) `cancelled backfill classifies what it imported` — cancel after the first page; every stored transaction has a classification row and a self-transfer pair on that page is not counted in `monthSummary(...).spend`; (b) same for a run whose archive throws on page 2; (c) `watchSettled is false during a run and true after` — collect the stream across a multi-page backfill: starts `true` (empty), goes `false` at the first page, ends `true`; (d) `monthSummary.settled is false mid-run`.
- [ ] **Step 2:** Run `dart test test/settled_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement: run `classify` in a `finally` (or equivalent) in all three runs in `history.dart`, so cancel and failure classify too; set `_classifiedChecked = false` when a run ends without its final classify; track the running state already held in `_singleFlight`/`_historyRunning` and combine it with `hasUnclassified()` for `watchSettled`/`isSettled`/`MonthSummary.settled`.
- [ ] **Step 4:** `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart`; `dart analyze --fatal-infos`. Expected: pass, 100%.
- [ ] **Step 5:** Commit `fix(engine): classify at the end of every run; settled signal (#95)`.

### Task 2: App — offline vs unreachable, shared states, entitlement from cache first

**Files:** `mobile/lib/app/api/api_client.dart` (and its exception type), `mobile/lib/widgets/states.dart`, `mobile/lib/app/premium/entitlement_controller.dart`, purchase/restore error mapping (`lib/app/premium/*` or `lib/features/premium/*`), `lib/l10n/app_en.arb` (the shared strings above), tests.

**Produces:**
- `ApiException` kinds: `offline` (no connection: socket/DNS/host lookup failures), `unreachable` (timeout, 5xx, TLS/handshake), plus the existing auth/client kinds. `isNetwork` keeps working for current callers (true for `offline` and `unreachable`). A failed local session read is not `offline`.
- `OfflineState` / `UnreachableState` widgets (or one `NetworkErrorState(kind)`) in `states.dart`, with a retry callback; and `networkErrorStateFor(Object error, {VoidCallback onRetry})` that picks the right one or falls back to the existing `ErrorState`.
- Entitlement: on start, apply the cached verified token at once (when it verifies and is within grace) before the network call; a network failure keeps it; after grace, Free plus a visible "can't confirm Premium" note instead of silently Free. Purchase/restore failures when offline say "No internet".

- [ ] **Step 1: Failing tests:** `ApiClient` maps a `SocketException` to `offline`, a timeout and a 503 to `unreachable`; `networkErrorStateFor` shows "No internet" vs "Can't reach Fincy"; entitlement with a valid cached token and a hanging network is Premium immediately; offline purchase failure shows "No internet".
- [ ] **Step 2:** Run them. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** From `mobile/`: `flutter gen-l10n`, `flutter analyze --fatal-infos`, `flutter test --coverage && dart run tool/check_coverage.dart`. Expected: pass, 100%.
- [ ] **Step 5:** Commit `fix(app): tell offline from unreachable; entitlement from cache first (#95)`.

## Wave 2 (parallel, after Wave 1 is merged)

### Task 3: Gate on-device totals on the settled signal

**Files:** `mobile/lib/app/providers.dart` (`settledProvider` from `watchSettled`, `weekSpendProvider`, `recentDebitsProvider`, `overallBudgetProvider` fallbacks), `lib/features/home/*` (hero, week, recent), `lib/features/insights/*` (incl. patterns section), `lib/features/budgets/*`, `lib/features/transactions/*` (summary), `lib/features/premium/trends_data.dart` and trends/recurring pages, `lib/features/profile/supported_banks*` (`?? {}` / `?? 0`), tests.

- While `settledProvider` is not `true`, every total (spent, received, to review, unsure, week bars, budget usage, trends, recurring, insight figures) shows the shared "Reading your messages" state or a placeholder with that label, never a number; lists of individual payments may show (amount, payee and date are facts) but no category/transfer tag on a row without a classification (`LedgerEntry.categorySource == CategorySource.none` and not yet classified — use what Task 1 exposes, add `LedgerEntry.classified` in the engine if needed).
- Loading and error never draw as zero: replace `?? 0` / `?? const Paise(0)` / `?? []` fallbacks on these providers with a loading or error state.
- Tests: Home with `settled=false` shows "Reading your messages" and no amount; switches to the amount when the stream turns `true`; week, budgets, insights, trends likewise; a loading week provider draws no zero bars.
- Commit `fix(app): no totals until the ledger is settled (#95)`.

### Task 4: Profile works offline

**Files:** `mobile/lib/features/profile/profile_page.dart`, `profile_strips.dart`, `data_pages.dart` (milestones), `ledger_insights.dart`, tests.

- On-device stats (savings %, payments, months, banks, personality, milestones from the ledger, the budget strip) render from the engine alone, gated on `settledProvider` (Task 3's provider; if Task 3 is not merged yet, add it in `providers.dart` exactly as `final settledProvider = StreamProvider<bool>((ref) => ref.watch(engineProvider).watchSettled());`).
- Only the parts that need `/v1/me` (name, phone, account) show the shared offline/unreachable state, inline.
- The invite milestone is "unknown" (no tick, no "not done") while `referralProvider` is loading or failed.
- Tests with the network failing: stats show; account block shows "No internet"; milestone not marked not-done.
- Commit `fix(profile): on-device stats never wait on the backend (#95)`.

### Task 5: Splits keeps on-device balances offline

**Files:** `mobile/lib/features/splits/pending_people.dart`, `splits_page.dart`, `new_split_page.dart`, person and settle pages, tests.

- `pendingPeopleProvider` gets the user id from the key store's data owner (`data_owner`, written at sign-in, `lib/app/local_data.dart`) instead of `/v1/me`; it never needs the network.
- Splits tab: pending (device) balances always render; the server part shows the shared offline/unreachable state inline when it fails; the combined "get back / you owe" total is shown only when both parts are loaded, otherwise each part's own total with a note.
- A split among only pending people can be created offline.
- Person and Settle: while refreshing, mark the net as updating and do not prefill the settle amount from a stale net.
- Tests for each with the network failing.
- Commit `fix(splits): device balances work offline; no mixed totals (#95)`.

## Finish

Full `npm test`; final whole-branch review on Opus; docs (`ARCHITECTURE.md` §2 settled signal and network states, `COMMON_FOOTSHOTS.md` "raw class counted mid-import", `REVIEW_CHECKLIST.md` "no wrong data" item, `STATUS.md`); release APK on the phone.
