# Audit: Home "spent this month" 17k -> 7,993 (no new payments)
Paths relative to mobile/. E = packages/fincy_engine/lib/src.

## Root cause (CONFIRMED by reproduction)
Candidate 1's premise was slightly off: the interim read does NOT run classifyAll. It is worse.
- `_singleFlight` calls `_ensureClassified` BEFORE the run, then `_classifiedChecked=true` forever (E/engine.dart:176-186, 270-280). monthSummary's `_ensureClassified` (engine.dart:431) is a no-op for the rest of the session.
- Pages commit raw rows only. ingest writes `ledgerClass` = `spend` for every debit, `income` for every credit, `needsReview` for unlisted senders (E/pipeline/ingest.dart:232-234). No `txn_classification` row is written by ingest. `classifyAll` is "the only writer" (E/pipeline/classify_all.dart:34-36), and it runs once at the end (E/pipeline/history.dart:232-233, 247-248, 279).
- `monthSummary` uses a LEFT JOIN (E/store/database.dart:177-195) and `effectiveClassOf(txn, null)` falls back to the raw ingest class (database.dart:26-27). So until the final classify, every unclassified debit is spend: own-account transfers, card-bill payments, self-name transfers, user-excluded rows (excluded only applies via classifyAll), merchant/pattern results, scan matches, held `unsure` guesses, refund netting. Credits that are really transfers (card payment received, pair leg) count as income.
- Repro (scratch test, deleted; git status clean): 2 own-account legs (Kotak debit 300, PNB credit 300, 2 min apart) + 4 other debits (100..103), backfill pageLimit 2, monthSummary after each yielded page:
  - page1: spend=20500 classRows=0
  - page2: spend=40600 classRows=0
  - page3: spend=70600 income=30000 classRows=0 (pair counted as spend 300 AND income 300)
  - done:  spend=40600 income=0 classRows=6
  Interim overstated spend by 30000 paise (the whole transfer). Note both legs were on the SAME page, so the cross-page requirement in candidate 1 is not needed: nothing is classified until the end. 17k vs 7,993 (~2.1x) is consistent with transfers/card bills/own-name moves being 55% of debits in a real inbox.
- Duration: the whole backfill (thousands of SMS, many pages), because classify is called once after the last page. Each page commit emits watchLedger (watchLedger reads transactions, engine.dart:295-306), so Home recomputes and shows a growing, wrong number every page. Same for `budgetUsage` (E/budgets/budgets.dart:90 uses effectiveClassOf), `recurring` (E/recurring/recurring.dart:38), weekSpendProvider (lib/app/providers.dart:61-75, from watchLedger entries built with effectiveClassOf at engine.dart:617).
- Candidate sub-items (companion merge, refund guard, card-bill pairing, held guesses, skeleton upgrade): all are inside classifyAll or ingest and all are deferred or partially applied the same way. Companion merge IS applied at ingest per page (ingest.dart:215-220), but a partner on a later page creates a separate row until then (SUSPECTED, not run; follows from `_mergePartner` looking only at stored rows). Rescan upgrades skeletons per page (`rescan:` flag, history.dart:60,75), so spend changes mid-rescan too (SUSPECTED).

## Persistent wrong totals (CONFIRMED by reading)
- Cancelled or failed import skips classify (history.dart:229-233: `classify()` only after the pass completes; an exception or stream cancel leaves it unrun). `ImportController.stop()` bumps epoch and `follow` returns, cancelling the stream (lib/app/import_controller.dart:121-128, 285-293). Failed run: `ImportFailed` (import_controller.dart:176-178).
- In the SAME session `_classifiedChecked` is already true, so nothing reclassifies; raw totals stay until the next `ingest()` / user action that calls `reclassify` (engine.dart:208, 363, 368, 388, 477, 507, 522, 558) or until app restart (new engine -> `hasUnclassified` -> reclassify, engine.dart:182-185). This matches "after a refresh it dropped": restart/next classify.
- Catch-up after a finished backfill: same. New rows have no class row until the end of the run; old rows keep stale rows, so month total = classified old + raw new.

## 2. Stale caching (mostly refuted)
- Final classifyAll always emits: it does `delete(...).go()` + batch insert of all rows inside one transaction (classify_all.dart:34,157-158). Drift notifies on any write regardless of value equality; watchLedger reads txn_classification (engine.dart:299-305). REFUTED as a stale-forever cause.
- monthSummaryProvider is a plain autoDispose-free `FutureProvider.family` watching ledgerProvider (lib/app/providers.dart:50-56); no keepAlive. It recomputes per emission. Overlapping recomputes: Riverpod drops the older future; OK. `trends_data` (lib/features/premium/trends_data.dart:19-27) and budgets (lib/features/budgets/budget_providers.dart:10-12) also watch ledgerProvider, so not stale but equally wrong mid-import.
- SUSPECTED minor: during reload Home may show the previous value (FutureProvider keeps `.value` while loading, lib/features/home/home_page.dart:232). A late interleaved emission is possible but not a persistent cause. Manual refresh `ref.invalidate(monthSummaryProvider)` at home_page.dart:321 just recomputes from the DB.
- The `stop()`/wipe path: classify skipped, see above.

## 3. Concurrency (SUSPECTED, not reproduced)
- No lock for classifyAll. `_historyRunning` guards only history runs (engine.dart:262-281). `ingest()` (live SMS) and user actions call `reclassify()` any time, including mid-backfill (engine.dart:198-209). `ingest()` also does not check `_historyRunning`.
- classifyAll is one `db.transaction` that reads then rewrites everything (classify_all.dart:36-160). Drift serialises transactions on one executor, so two classifyAll cannot interleave writes; and commitPage is also a transaction (history.dart:65-73). Net: no torn state, but a mid-backfill `ingest()` classifies partial data (rows present so far), then later pages are raw again: classified+raw mix. Not an interleaving bug, a freshness one.
- `_ensureClassified` read-vs-import: `_classifiedChecked` is set only after `reclassify` completes (engine.dart:184-186), so two concurrent first reads can both run classifyAll; harmless (serialised, idempotent).

## 4. Other causes of ~2x with no new SMS (none found beyond the above)
- Month boundary: `istMonthRangeUtc` in IST (providers.dart:38-41, engine.dart:430); Home uses `istYearMonth(now)`. Not checked further; a 2x swing from timezone is implausible.
- Excluded rows: summed from `user_decisions` via `_excludedIds` but `ledgerClass` already reflects exclusion only after classify (classify_all.dart:49 inputs `excluded`); raw rows ignore exclusion. Covered by root cause.
- Pattern auto-apply and rules only change category, not spend; `needsReview` held guesses move between spend/review only through classify (classify_all.dart:46-57).

## Import signal available today
- App: `ImportController` state `ImportIdle | ImportRunning | ImportRescanning | ImportDone | ImportFailed | ImportPermissionMissing | ImportUnsupported` (lib/app/import_controller.dart:11-62). Subtlety: a catch-up after `ImportDone` stays `ImportDone` (`_quiet`, :256-275), so it does NOT signal running. Rescan sets `ImportRescanning` only after state was `ImportDone` (:229, 236-246).
- Engine: `importState()` = backfillDone/lowestId/highestId from cursors (E/pipeline/history.dart:33-39); no running flag publicly exposed (`_historyRunning` is private, engine.dart:262). `hasUnclassified()` (database.dart:135-143) is the DB-truth signal: "some txn has no class row".

## Where to make totals provisional
Option A, engine-level `MonthSummary.provisional` (computed as `hasUnclassified()` in monthSummary, plus `_historyRunning`):
- + Truth lives next to the data; also covers cancelled/failed runs, ingest, and persistent raw rows (the persistent case above); no app wiring; same flag for budgets/trends.
- - Needs a model + API change across Home, budgets, trends, week spend; the cursor and flag are per-engine; `_historyRunning` mid-run catch-up after done also flips it (fine).
Option B, app-level gating on `ImportController`:
- + Small, UI-only (hide or dim the number while `ImportRunning`).
- - Misses cancelled/failed runs (persistent raw totals), quiet catch-up (`_quiet`), rescan gaps, and live `ingest()`; duplicates the rule in every widget.
Better root fix (engine): classify per page inside `commitPage` (or at least reclassify when `hasUnclassified`, and re-run `_ensureClassified` on every read rather than once). Costly: classifyAll is O(all rows) per page. Cheaper: make read-side never use raw class (treat missing class row as "provisional/not counted") so the number only grows with correct data. Recommend: engine-level `provisional = hasUnclassified() || historyRunning` AND reset `_classifiedChecked` on failed/cancelled runs (in `_singleFlight` finally) so the next read repairs; UI shows "calculating" instead of a figure while provisional.
