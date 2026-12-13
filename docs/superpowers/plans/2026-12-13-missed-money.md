# Missed Money Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stop missing money: read `₹` amounts and slice notifications, let the user add money received by hand, flag balance gaps between bank SMS, and import bank statement PDFs.

**Architecture:** All parsing, balance math, statement reading and matching live in the pure-Dart engine (`mobile/packages/fincy_engine`) behind the `FincyEngine` facade. The app adds UI (Add page switch, Home notice, Balance checks page, statement import page) and two thin platform pieces: a Pigeon method for the gap alert (Android; iOS no-op), and PDF text extraction through `pdfrx` behind a small app-side interface.

**Tech Stack:** Dart/Flutter, drift (SQLite3MultipleCiphers), Riverpod, go_router, Pigeon, Kotlin. New deps: `pdfrx` (PDFium, BSD-3), `file_selector` (flutter.dev).

**Spec:** `docs/superpowers/specs/2026-12-13-missed-money-design.md` (read it first; decisions #192-#194).

## Global Constraints

- Read `docs/CODING_RULES.md`, `docs/UI_RULES.md`, `docs/COMMON_FOOTSHOTS.md` before coding. UI code: no raw numbers except 0, 1, infinity in `lib/features` and `lib/widgets` (`test/app/no_raw_style_test.dart`); every string in `lib/l10n/app_en.arb`; boxes are `FincyCard`; snacks via `showFincySnack`; appearing sections use `Reveal`.
- Money is `Paise` (int paise). Times stored UTC, shown IST. Clock from the injected clock provider only (`nowProvider` / `clockSourceProvider`), never `DateTime.now()` in features.
- No raw SMS, notification, statement or PDF text, and no PDF password, is ever stored, logged or sent. Logs carry enums and counts only.
- Tests: feature-level, one file per feature; extend the existing feature test where one exists. No mocking of Fincy code; fake only platform channels, the clock and the PDF boundary. 100% line coverage (app and engine) is enforced.
- Never `dart format` `lib/platform/contract.g.dart` or the Kotlin/Swift generated contract; regenerate with `dart run tool/gen_contract.dart` (from `mobile/`).
- Engine codegen after table changes: `cd mobile/packages/fincy_engine && dart run build_runner build --delete-conflicting-outputs`; commit generated output. l10n: `cd mobile && flutter gen-l10n`.
- Per-task test runs are targeted (own test files only). The controller runs the full suite (`npm test` from the root) once at the end.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A statement whose first row has no opening balance and no Dr/Cr marker: the first row is only an anchor, never imported with a guessed direction. (Task 6 test `first row without opening balance is an anchor only`.)
2. A balance phrase inside a credit-card SMS ("Avl Lmt", "available credit limit"): never stored as a balance, so no gap. (Task 2 test `card limit is not a balance`.)
3. Two SMS read out of order, which make a gap followed by the opposite gap: neither shows. (Task 3 test `opposite gaps back to back are noise`.)
4. Importing the same statement twice: the second import adds 0. (Task 7 test `re-import adds nothing`.)
5. A gap explained later by a hand-added entry carrying the gap's account: the gap disappears with no dismissal. (Task 4 test `manual entry on the account closes the gap`.)

---

### Task 1: Generic reader reads `₹`; slice notification templates; notifications count without an account

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/parse/generic.dart:42-45` (`_currency`), `:27-40` (`genericCountsAlone`)
- Modify: `mobile/packages/fincy_engine/lib/src/pipeline/ingest.dart:~524-534` and `mobile/packages/fincy_engine/lib/src/pipeline/classify_all.dart:~633-648` (callers)
- Modify: `mobile/assets/parser/bundle.json` (version +1; slice templates)
- Test: `mobile/packages/fincy_engine/test/generic_test.dart`, `test/notification_ingest_test.dart`, `test/fixtures/notifications.json`
- Docs: `docs/COMMON_FOOTSHOTS.md` (new entry: `\b` before `₹` never matches; use `(?:\b(?:rs\.?|inr)|₹)`); remove the "bare ₹" item from `docs/STATUS.md` "Next up" parked list.

**Interfaces:**
- Produces: `bool genericCountsAlone({required Direction direction, required String? accountLast4, required String? counterparty, required String? upiId, required String? reference, String? creditHint, bool fromPaymentApp = false})`. With `fromPaymentApp: true` the `accountLast4 != null` requirement is dropped; everything else is unchanged.

- [ ] **Step 1: Failing tests.** In `generic_test.dart` add `reads rupee-sign amounts`: `readGeneric` on `'Received ₹480 from Rahul Kumar'`, `'Received ₹ 480 from Rahul'`, `'₹1,00,000.50 credited to a/c XX1234'` returns amounts 48000, 48000, 10000050 paise. Add `notification generic reading counts without an account` / `sms generic reading without an account stays in review`: `genericCountsAlone(direction: credit, accountLast4: null, counterparty: 'Rahul', ..., fromPaymentApp: true)` is true; same with `fromPaymentApp: false` is false.
- [ ] **Step 2: Failing fixtures.** In `notifications.json` add slice fixtures (package `indwin.c3.shareapp`) with `expect` like the existing entries: title `Payment received`, text `You have received ₹480 from RAHUL KUMAR` → credit 48000, counterparty `RAHUL KUMAR`; text `₹480 received from Rahul Kumar` → credit; title `Rahul Kumar sent you ₹480` text `` → credit; text `Paid ₹250 to Blinkit` → debit 25000; text `Sent ₹99 to ravi@okaxis` → debit. In `notification_ingest_test.dart` add `slice credit notification becomes a counted credit`: ingest the first fixture through `engine.ingestNotifications` and assert one transaction, direction credit, amount 48000, ledger class not `needsReview`.
- [ ] **Step 3: Run** `cd mobile/packages/fincy_engine && dart test test/generic_test.dart test/notification_ingest_test.dart` → FAIL.
- [ ] **Step 4: Implement.** `_currency` becomes `r'(?:\b(?:rs\.?|inr)|₹)\s*:?\s*([\d,]+(?:\.\d+)?)'`. Add `fromPaymentApp`. Callers pass `fromPaymentApp: true` when the event's channel is `Channel.notification` (in `classify_all.dart`, when every event of the row is a notification: use `db.channelsOf`). Add slice templates to `bundle.json` in the style of `phonepe_notif_*` (`senders: ["SLICE"]`, `channels: ["notification"]`, `verified: false`, `note: "guessed format, confirm on a device"`): ids `slice_notif_received` (`(?:you have )?received (?:rs\.?|inr|₹)\s*(?<amount>…) from (?<counterparty>[^\n]+?)(?= on | via |\s*(?:\n|$))`), `slice_notif_amount_received` (`(?:rs\.?|inr|₹)\s*(?<amount>…) received from (?<counterparty>…)`), `slice_notif_sent_you` (`(?<counterparty>[^\n]+?) sent you (?:rs\.?|inr|₹)\s*(?<amount>…)`), `slice_notif_paid` (`(?:paid|sent) (?:rs\.?|inr|₹)\s*(?<amount>…) to (?<counterparty>…)`). Confirm the app code is `SLICE` (`codes: {app.app.toUpperCase(), …}` in `parser.dart` `parseNotification`; the slice app entry has `bank: slice`, so slice bank senders also apply; make sure no slice SMS template wrongly fires on the notification channel). Bump `version`.
- [ ] **Step 5: Run** the two test files plus `test/parser_test.dart test/sms_corpus_test.dart test/robust_parse_test.dart test/gate_policy_test.dart` → PASS (the corpus must not regress).
- [ ] **Step 6: Commit** `fix(parse): read ₹ amounts in the generic reader; slice notification templates`.

### Task 2: Store the available balance per event (schema v14)

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/domain/transaction.dart` (`TransactionFacts`), `lib/src/parse/parser.dart` (set the balance), `lib/src/store/tables.dart`, `lib/src/store/database.dart` (v14 migration), `lib/src/pipeline/ingest.dart` (`_outcomeColumns`, rescan fill like `_fillHintOfDuplicate`)
- Test: `test/parser_test.dart`, `test/migration_test.dart`, `test/history_test.dart` (rescan fill)
- Docs: `docs/ARCHITECTURE.md` §9 schema (balance column, `balance_gap_dismissals`), §2 current state.

**Interfaces:**
- Produces: `TransactionFacts.balance` (`Paise?`): the quoted available balance, set only when the message names an account ending (`accountLast4 != null`) and `balanceIn(text)` finds one. Column `source_events.balance_paise` (INTEGER NULL). Table `balance_gap_dismissals(bank TEXT, account_last4 TEXT, from_event_id INTEGER, to_event_id INTEGER, PRIMARY KEY(from_event_id, to_event_id))`, drift class `BalanceGapDismissals`. `schemaVersion => 14`.

- [ ] **Step 1: Failing tests.** `parser_test.dart`: `keeps the quoted balance of an account` (a template debit SMS with `Avl Bal Rs 9,520.00` and `a/c XX1234` → `facts.balance == Paise(952000)`); `no account, no balance` (balance phrase but no account → null); `card limit is not a balance` (card SMS with `Avl Lmt Rs 50,000` → null). `migration_test.dart`: extend `upgrades v1 to v13…` to v14 and add `v13 to v14 adds balance_paise and balance_gap_dismissals` (open a v13 file, migrate, insert a row with `balance_paise`). `history_test.dart`: `a rescan fills the balance of messages already stored` (ingest an SMS with the old bundle version, null the column, rescan with the bumped version, assert the column is filled).
- [ ] **Step 2: Run** the three files → FAIL.
- [ ] **Step 3: Implement.** Set the balance in one place in `Parser` after any `Parsed` outcome (template or generic) from the message text. Write it in `_outcomeColumns`. In the rescan path, add `_fillBalanceOfDuplicate` next to `_fillHintOfDuplicate`: it writes `balance_paise` on the stored event when it is null. Migration step `if (from < 14 && to >= 14) { addColumn(sourceEvents, sourceEvents.balancePaise); createTable(balanceGapDismissals); }`. Regenerate drift. `wipe()` already clears all tables; add `balance_gap_dismissals` to the wipe test if the test lists tables.
- [ ] **Step 4: Run** the three files plus `test/engine_test.dart` → PASS.
- [ ] **Step 5: Commit** `feat(engine): store the available balance of each bank message (schema v14)`.

### Task 3: Balance-gap detector and engine API

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/reconcile/balance_gaps.dart`
- Modify: `lib/src/engine.dart` (facade methods), `lib/fincy_engine.dart` (export `BalanceGap`)
- Test: Create `test/balance_gaps_test.dart`

**Interfaces:**
- Consumes: `source_events.balance_paise`, `balance_gap_dismissals` (Task 2); `sameAccount` (`lib/src/.../accounts.dart`).
- Produces:
  ```dart
  final class BalanceGap {
    final String bank;            // bank of the account
    final String accountLast4;
    final Paise amount;           // always positive
    final Direction direction;    // credit = more money than Fincy saw
    final DateTime from, to;      // S1 and S2 received times (UTC)
    final int fromEventId, toEventId;
  }
  // FincyEngine
  Future<List<BalanceGap>> balanceGaps({required DateTime now}); // open gaps, newest `to` first
  Future<void> dismissBalanceGap(BalanceGap gap);
  Future<List<BalanceGap>> takeUnnotifiedBalanceGaps({required DateTime now}); // open gaps with toEventId above cursor `balanceGapNotified`; advances the cursor to the max toEventId returned
  ```

- [ ] **Step 1: Failing tests** in `balance_gaps_test.dart`, each through the facade with SMS fixtures built with `smsOf` (debits/credits on `a/c XX1234` quoting `Avl Bal`):
  - `balances that add up give no gap` (bal 10,000 → debit 500 bal 9,500 → credit 200 bal 9,700).
  - `a missed credit shows as money received` (bal 10,000 → debit 500 quoting bal 9,980: gap credit ₹480, `from`/`to` are the two SMS times, bank and account set).
  - `a missed debit shows as money spent` (negative gap → direction debit).
  - `rows of every class count` (a self-transfer between the balances explains it).
  - `an app notification with no account explains an equal gap` (slice notification credit ₹480 between the two SMS, same bank or unknown bank).
  - `opposite gaps back to back are noise` (gap +480 then −480 on the next pair → none).
  - `gaps older than 90 days and under ₹1 are not shown`.
  - `a dismissed gap stays hidden`.
  - `takeUnnotifiedBalanceGaps returns each gap once`.
  - `other accounts do not mix` (two accounts, interleaved).
- [ ] **Step 2: Run** `dart test test/balance_gaps_test.dart` → FAIL.
- [ ] **Step 3: Implement `List<BalanceGap> findBalanceGaps(List<BalanceSnapshot> snapshots, List<LedgerMove> moves, Set<(int,int)> dismissed, DateTime now)`** as a pure function in `balance_gaps.dart`, plus the queries in the facade that build its inputs (snapshots: parsed events with `balance_paise` and `account_last4`, ordered by `received_at`, then id; moves: every transaction with its signed amount, account, bank and the event ids linked to it). Algorithm:
  ```
  group snapshots by account (bank + suffix-compatible account_last4)
  for consecutive S1, S2 in a group:
    window = moves with account matching, occurredAt in (S1.at, S2.at],
             plus the move linked to S2 itself (even if its time equals S1's)
             minus the move linked to S1
    gap = S2.balance - (S1.balance + Σ signed(window))
    if gap != 0 and an account-less move on the same or unknown bank in (S1.at, S2.at]
       has signed amount == gap: gap = 0
    record (S1, S2, gap)
  drop pairs where gap_k != 0 and gap_{k+1} == -gap_k (both)
  keep |gap| >= 100 paise, S2.at >= now - 90 days, not dismissed
  ```
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(engine): find balance gaps between bank messages`.

### Task 4: Money received by hand in the engine

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/engine.dart:1585-1640` (`addManualExpense`, `_addManualRow`)
- Test: `test/engine_additions_test.dart` (existing manual-expense tests), `test/balance_gaps_test.dart`

**Interfaces:**
- Produces:
  ```dart
  Future<int> addManualExpense({required Paise amount, required DateTime occurredAt, required String label, String category = defaultCategory, String? bank, String? accountLast4});
  Future<int> addManualIncome({required Paise amount, required DateTime occurredAt, required String label, String category = 'from_people', String? bank, String? accountLast4});
  ```
  `bank` defaults to `manualBank`. Income: a credit row with `ledgerClassOf(Direction.credit)`, the category written as a user decision through the same path as `setCategory` (throws `ArgumentError` for a non-income category or amount ≤ 0).

- [ ] **Step 1: Failing tests.** `engine_additions_test.dart`: `adds money received by hand` (₹480, `from_people` → ledger entry is a credit, income counted in the month summary, category `from_people`); `money received rejects a spend category`. `balance_gaps_test.dart`: `manual entry on the account closes the gap` (the missed-credit setup, then `addManualIncome(amount: 48000, occurredAt: between, bank: <gap bank>, accountLast4: '1234')` → `balanceGaps` empty).
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** `_addManualRow` with a `Direction` parameter, plus `bank`/`accountLast4`.
- [ ] **Step 4: Run** both files plus `test/income_category_test.dart` → PASS.
- [ ] **Step 5: Commit** `feat(engine): add money received by hand`.

### Task 5: Add page: Spent / Received switch, date row, prefill route

**Files:**
- Modify: `mobile/lib/features/add/add_expense_page.dart`, `mobile/lib/app/router.dart:232`, `mobile/lib/app/routes.dart` (`Routes.addPrefilled(...)`), `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/add_expense_test.dart`

**Interfaces:**
- Consumes: `addManualIncome`, `addManualExpense` with `bank`/`accountLast4` (Task 4); `kIncomeCategories` (`lib/app/categories.dart:29`); the splits calendar picker (find it under `lib/features/splits/`, #186; reuse, do not copy).
- Produces: `Routes.add` accepts query `dir` (`in`|`out`), `amount` (paise), `at` (UTC millis), `bank`, `acct`. Helper `String Routes.addPrefilled({required Direction direction, required Paise amount, required DateTime at, String? bank, String? accountLast4})`.

- [ ] **Step 1: Failing widget tests** in `add_expense_test.dart`: `received switch shows income categories and saves a credit` (tap Received, chips show `From friends & family` first and no `Food`, type 480, save → engine has a credit of 48000); `date row picks an earlier day` (open picker, pick yesterday → saved `occurredAt` is that IST day); `prefilled route opens on received with amount, date and account` (push `Routes.addPrefilled(...)` → Received selected, ₹480 shown, save carries bank and account). Run them at text scale 2.0 and 320×568 like the existing tests.
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/add_expense_test.dart` → FAIL.
- [ ] **Step 3: Implement.** A two-option segmented switch at the top (copy the app's existing segmented style, for example the Splits Groups/Overview tabs); the title follows the direction (`Add expense` / `Add money received`). A date row under the amount ("Today" or the IST date) opens the calendar picker (no future days, `currentDate` from the injected clock). New ARB keys: `addSpent`, `addReceived`, `addTitleReceived`, `addDate`, `addToday`, `addSavedReceived`.
- [ ] **Step 4: Run** the file plus `test/features/chooser_test.dart test/app/routes_test.dart test/app/no_raw_style_test.dart` → PASS.
- [ ] **Step 5: Commit** `feat(add): add money received by hand, with a date`.

### Task 6: Statement reader (pure Dart)

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/statement/statement_reader.dart`
- Modify: `lib/fincy_engine.dart` (exports)
- Test: Create `test/statement_reader_test.dart` and `test/fixtures/statements/*.txt` (synthetic page text in 4 layouts: HDFC-like `Date Narration Chq/Ref Value Dt Withdrawal Deposit Closing Balance`, SBI-like `Txn Date Value Date Description Ref Debit Credit Balance`, ICICI-like with `dd-MMM-yyyy`, Canara-like with multi-line narration and `Opening Balance`)

**Interfaces:**
- Consumes: `readGeneric`'s payee extraction. Expose the payee reader in `generic.dart` as `CounterpartyName? payeeIn(String text)` (and `String? referenceIn(String text)`); do not copy the patterns.
- Produces:
  ```dart
  final class StatementRow {          // text-carrying: not a data class, no toString of text
    final DateTime day;               // IST calendar day as UTC midnight of that IST date
    final Paise amount; final Direction direction; final Paise balance;
    final CounterpartyName? payee; final String? reference;
    final int positionInDay;          // 0-based order of rows on that day
  }
  final class StatementReading {
    final String? bankId;             // bundle bank id found in the header, or null
    final String? accountLast4;
    final DateTime? from, to;         // first and last row day
    final List<StatementRow> rows;    // rows that passed the balance check
    final int unreadable;             // rows that failed it (anchor row not counted)
    bool get readable;                // rows.isNotEmpty && rows.length >= unreadable
  }
  StatementReading readStatement(List<String> pages, ParserBundle bundle);
  ```
- [ ] **Step 1: Failing tests:** `reads each layout` (per fixture: row count, first and last row amount/direction/balance, account `1234`, bank id); `first row without opening balance is an anchor only`; `Dr/Cr marker sets the first row's direction`; `multi-line narration joins the previous row`; `a row whose amount breaks the balance chain is unreadable`; `mostly unreadable text is not readable`; `scan-like empty text gives no rows`; `never throws` (random strings and the fixtures cut at random points).
- [ ] **Step 2: Run** `dart test test/statement_reader_test.dart` → FAIL.
- [ ] **Step 3: Implement** per spec D "Reading rows". Dates: `dd/mm/yyyy`, `dd/mm/yy`, `dd-mm-yyyy`, `dd-mm-yy`, `dd MMM yyyy`, `dd-MMM-yy`, `dd-MMM-yyyy` (Indian day-first only). Amount tokens: `[\d,]+\.\d{2}` optionally followed by `Cr`/`Dr`. A line whose first token is a date and has at least two amount tokens starts a row; the last amount is the balance; the amount is `|balance - previousBalance|`, and it must equal one of the row's other amount tokens, otherwise the row is unreadable (and the next row anchors on this row's balance). Opening balance: a line matching `opening balance` with one amount.
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** `feat(engine): read bank statement text into rows`.

### Task 7: Statement import: match, add, new `statement` channel

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/statement/statement_import.dart`
- Modify: `lib/src/ingest/channel.dart` (add `statement`), `lib/src/engine.dart` (facade), `mobile/lib/features/transaction/entry_display.dart:210` (`sourceLabel`: "Bank statement"), `mobile/lib/l10n/app_en.arb` (`sourceStatement`), and every other exhaustive `switch` on `Channel` the analyzer flags
- Test: Create `test/statement_import_test.dart`; extend `mobile/test/features/transaction_test.dart` (source label)
- Docs: `docs/ARCHITECTURE.md` (statement channel and import), `docs/SECURITY.md` (statement text and password never stored; rows on the phone only), `docs/TESTING_CHECKLIST.md` and `docs/REVIEW_CHECKLIST.md` (statement import checks)

**Interfaces:**
- Consumes: `StatementReading` (Task 6); `balance_paise` (Task 2).
- Produces:
  ```dart
  final class StatementPreview { final int alreadyInFincy; final int toAdd; final int unreadable; }
  Future<StatementPreview> previewStatement(StatementReading reading, {required String bank, required String? accountLast4});
  Future<int> importStatement(StatementReading reading, {required String bank, required String? accountLast4}); // rows added; classifies after
  ```
  Added rows: `source_events` channel `statement`, outcome `parsed`, `external_id` = hex HMAC (engine fingerprint key) of `account|yyyy-mm-dd|amount|direction|balance|positionInDay`, `balance_paise` set, `received_at` = `occurred_at` = the day at 12:00 IST; then a transaction linked by `txn_events`, `ledgerClassOf(direction)`. Never enters `_crossChannelMatch`.
- [ ] **Step 1: Failing tests:** `matches rows already in Fincy` (ledger has the SMS debit of a statement row dated the same IST day, ±1 day too → `alreadyInFincy` counts it, nothing added); `UTR match wins over a closer date`; `matching is one-to-one` (two equal statement rows, one ledger row → one matched, one added); `adds the missing rows as statement payments` (amount, direction, payee, source channel `statement`, counted in the month); `re-import adds nothing`; `added rows carry their balance and close a gap` (the Task 3 missed-credit setup, statement with the ₹480 credit → `balanceGaps` empty); `a ledger row without account on the same bank matches`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.** Matching is set-based and deterministic: candidates per statement row sorted by (UTR equal first, then |day difference|, then ledger id); assign greedily over statement rows in order; a ledger row is used once.
- [ ] **Step 4: Run** `dart test test/statement_import_test.dart test/cross_channel_test.dart test/engine_test.dart`, and `cd mobile && flutter test test/features/transaction_test.dart` → PASS.
- [ ] **Step 5: Commit** `feat(engine): import statement rows, matched one-to-one with the ledger`.

### Task 8: Balance-gap Home notice and Balance checks page

**Files:**
- Create: `mobile/lib/features/balance/balance_gaps.dart` (provider), `mobile/lib/features/balance/balance_checks_page.dart`
- Modify: `mobile/lib/features/home/home_page.dart:~396-418` (notice after the notification nudge), `mobile/lib/app/routes.dart` + `router.dart` (`Routes.balanceChecks = '/balance-checks'`), `app_en.arb`
- Test: Create `mobile/test/features/balance_checks_test.dart`

**Interfaces:**
- Consumes: `balanceGaps`, `dismissBalanceGap` (Task 3); `Routes.addPrefilled` (Task 5).
- Produces: `balanceGapsProvider` (`FutureProvider<List<BalanceGap>>` that refreshes when the settled snapshot changes; copy the pattern of the linked-suggestions provider, which "follows the settled snapshot", #121f). `Routes.balanceChecks`.

- [ ] **Step 1: Failing widget tests:** `home shows the newest gap with Add it and Not now` (copy: "₹480 more in slice ••1234 than Fincy saw. Money received?" and the window "Between 12 Dec, 3:10 pm and 13 Dec, 9:02 am"); `Add it opens Add prefilled`; `Not now hides it`; `with 2 gaps the notice links to Balance checks` ("+1 more"); `Balance checks lists every gap with Add it, Not now and Import statement`; `a negative gap says money spent`; text scale 2.0 and 320×568.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** with `_NoticeBanner` / `Reveal` on Home and the page with `FincyCard` rows. Import statement goes to `Routes.statementImport` (Task 10; until then route to `Routes.settingsSection` import, and Task 10 switches it).
- [ ] **Step 4: Run** the file plus `test/features/home_test.dart test/app/no_raw_style_test.dart` → PASS.
- [ ] **Step 5: Commit** `feat(home): balance-gap notice and Balance checks page`.

### Task 9: Balance-gap notification (Android; iOS no-op)

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart` (new message and method), regenerate (`dart run tool/gen_contract.dart`), `mobile/android/app/src/main/kotlin/com/fincy/fincy/contract/ContractHost.kt`, the alert-posting Kotlin next to the payment alerts (`notify/`), `mobile/ios/Runner/ContractHost.swift` (no-op), `mobile/lib/features/alerts/payment_alerts.dart` (post after sync), `mobile/test/support/fake_host_api.dart`
- Test: `mobile/test/features/alerts/payment_alerts_test.dart`; a Kotlin unit test only if the Kotlin side has logic beyond building the notification

**Interfaces:**
- Consumes: `takeUnnotifiedBalanceGaps` (Task 3); `Routes.balanceChecks` (Task 8); `openAppAt(route)` routing.
- Produces: `class BalanceGapAlertMsg { String title; String body; String publicTitle; String route; }` and `void postBalanceGapAlert(BalanceGapAlertMsg msg)` ("Android: posts one balance-check notification on the payment alerts channel; tapping opens [route]. iOS: no-op.").

- [ ] **Step 1: Failing tests** in `payment_alerts_test.dart`: `a new gap posts one balance-check alert` (fake host records `BalanceGapAlertMsg` with title "Fincy noticed ₹480 more in slice ••1234", body "Tap to check", route `/balance-checks`); `each gap alerts once`; `no alert while payment alerts are off`; `hide amounts drops the amount` (title "Fincy noticed money in slice ••1234 it didn't see"); the lock-screen version (`publicTitle`) is "Fincy · Balance check" with no amount.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.** Kotlin: build with the payment-alerts channel, `VISIBILITY_PRIVATE` with a public version using `publicTitle`, content intent through the same route mechanism as `openAppAt`. Regenerate the contract; do not format generated files.
- [ ] **Step 4: Run** the test file, `cd mobile && dart run tool/gen_contract.dart --check`, and `cd mobile/android && ./gradlew :app:testDebugUnitTest` → PASS.
- [ ] **Step 5: Commit** `feat(alerts): notify a balance gap`.

### Task 10: Statement import screen (both platforms)

**Files:**
- Modify: `mobile/pubspec.yaml` (`pdfrx`, `file_selector`; pick current stable versions with `flutter pub add`), `mobile/lib/main.dart` (`pdfrxFlutterInitialize()` if the engine API is used before any widget, per pdfrx README), `mobile/lib/features/profile/settings_pages.dart:225-226` (Import row on both platforms), `settings_extra_pages.dart:299` (replace the placeholder with a button to the import page), routes/router (`Routes.statementImport = '/import-statement'`), `balance_checks_page.dart` (switch to the new route), `app_en.arb`
- Create: `mobile/lib/features/statement/statement_pdf.dart` (boundary), `mobile/lib/features/statement/statement_import_page.dart`
- Test: Create `mobile/test/features/statement_import_test.dart`
- Docs: `docs/GOOGLE_PLAY_COMPLIANCE.md` (file picking without storage permission; Data safety: files the user chooses are read on the device, not collected), `site/privacy.html` (a statement section), `docs/ARCHITECTURE.md` §2 (deps and screen)

**Interfaces:**
- Consumes: `readStatement`, `previewStatement`, `importStatement` (Tasks 6-7).
- Produces:
  ```dart
  /// The only code that touches the PDF file. Faked in tests.
  abstract interface class StatementPdf {
    /// Opens [path]. Asks [password] when the file is locked; null from it cancels.
    /// Returns each page's text, or throws StatementPdfError.
    Future<List<String>> pagesOf(String path, {required Future<String?> Function(bool wrongBefore) password});
  }
  enum StatementPdfError { cancelled, unreadable }
  final statementPdfProvider = Provider<StatementPdf>((_) => PdfrxStatementPdf());
  final statementFilePickerProvider = Provider<Future<String?> Function()>(...); // file_selector openFile with PDF type group
  ```
  `PdfrxStatementPdf`: `PdfDocument.openFile(path, passwordProvider: ...)`, `page.loadText()` per page, `dispose()` in `finally`. It is excluded from coverage only if it cannot be reached without a device: add it to `mobile/tool/check_coverage.dart` exclusions with the reason "platform PDF engine".

- [ ] **Step 1: Failing widget tests** with a fake `StatementPdf` and picker: `pick, preview and import` (preview shows bank, ••1234, period, "38 already in Fincy · 4 new · 1 couldn't be read"; Add 4 payments → engine has them, snack "Added 4 payments from your statement"); `locked PDF asks for the password and asks again when wrong`; `cancel at the password goes back with nothing added`; `a scan shows the scan message` (pages with no text); `unreadable statement shows "Fincy couldn't read this statement"`; `the user can correct the account before importing`; `Settings shows Import on iOS too`.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement** the page: states pick → reading (progress) → preview → importing → done, plus the error states above. The password field is obscured, kept only in the page state, cleared on dispose; never logged.
- [ ] **Step 4: Run** the file plus `test/features/balance_checks_test.dart test/app/no_raw_style_test.dart test/app/routes_test.dart`, then `cd mobile && flutter analyze --fatal-infos` → PASS.
- [ ] **Step 5: Commit** `feat(import): import a bank statement PDF on the phone`.

---

## After the last task (controller)

- Full suite from the root: `npm run analyze` and `npm test` (100% coverage app and engine, Gradle, backend).
- Final whole-branch review (Opus), fix wave, then update `docs/STATUS.md` (Built, In progress, Next up, Waiting on owner with the spec's "Owner to check" list) and the session log.
