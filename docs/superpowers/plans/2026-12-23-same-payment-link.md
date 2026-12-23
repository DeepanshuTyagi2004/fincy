# Same Payment Link Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the user link two ledger rows that are one payment, so it counts once, and undo it.

**Architecture:** A `samePayment` decision on the copy holds the kept id and the undo data; the copy's `txn_events` move to the kept row. The engine hides copies from every reader of `transactions`. The payment page gets two More actions and a picker sheet.

**Tech Stack:** Dart, drift, Flutter, Riverpod.

**Spec:** `docs/superpowers/specs/2026-12-23-same-payment-link-design.md`

## Global Constraints

- Follow `docs/CODING_RULES.md` (100% line coverage of app and engine, no mocks of Fincy code, simple readable code, `ponytail:` comments) and `docs/UI_RULES.md`.
- No schema change. `user_decisions` kind is exactly `samePayment`.
- Candidate window: 7 days either side. Same `amountPaise` and `direction` as stored on the row.
- PR #106 rewrites parts of `pipeline/ingest.dart`: do not edit that file; put candidate handling in `store/database.dart`.
- No emulator or device. Run only the named test files; the controller runs the full suite.
- `dart format` only the files you touch, never `contract.g.dart`.

## Review Focus

1. After linking, the app must not stay "unsettled": `hasUnclassified` must ignore copies (a copy has no classification row).
2. A linked payment read again by a rescan must neither split, disappear nor go back to review.
3. A second, real payment of the same amount after linking must still get its own row (kept row has both channels).
4. Linking a review-held row to a counted one must not drop the payment from the totals.
5. Opening the copy's id (old alert, or the page the user linked from when the other one was kept) shows the kept payment.

---

### Task 1: Engine link and undo

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/pipeline/same_payment.dart`
- Modify: `lib/src/store/database.dart`, `lib/src/pipeline/classify_all.dart`, `lib/src/pipeline/classify_new.dart`, `lib/src/statement/statement_import.dart`, `lib/src/engine.dart` (all in the engine package)
- Test: `mobile/packages/fincy_engine/test/same_payment_test.dart`

**Interfaces (produced):**

```dart
// same_payment.dart
const decisionSamePayment = 'samePayment'; // declare in database.dart if the store needs it
Future<Map<int, int>> sameCopies(FincyDatabase db); // copy id -> kept id, direct link

// FincyEngine
/// Null when both carry a split, settle-up or clubbed group (nothing changes).
Future<({int keptId, int copyId})?> linkSamePayment(int txnId, int otherId);
Future<void> unlinkSamePayment(int copyId);
Future<List<LedgerEntry>> samePaymentCandidates(int txnId);

// LedgerEntry
final List<int> copyIds; // every copy, direct or through another copy; const [] by default
final List<int> directCopyIds; // those linked to this row itself
```

`linkSamePayment` throws `ArgumentError` for the same id twice, an unknown id, a cash part, a row that is already a copy, or a different amount or direction. `unlinkSamePayment` throws for a row that is not a copy. Both write in one transaction, then `reclassify()`.

Where copies are skipped (each is a trap if missed):
- `classifiedTransactions` (one place; serves ledger, summaries, budgets, groups, recurring), `hasUnclassified`;
- `classifyAll` rows and `classifyNew` frontier, next to the cash-part filters;
- statement import `candidate`, next to the cash-part filter;
- the balance-gap `moves` query in the engine; `suggestedBudget`'s first row.

`transactionsNear` and `transactionsNearAnyBank`: a hit that is a copy is replaced by its root kept row; one entry per root, carrying (`copyWith`) the `occurredAt` of whichever hit under that root is nearest `at`, the root's own included when it is a hit. So a later message near the copy joins the kept row.

`isUntouchedSingle`: false for a kept row (it always gets a decision or is guarded explicitly; do not rely on `looksRight`, which is not written when both are excluded). `deleteTransactions` also deletes the copies of the ids it deletes, transitively.

`setCategory`, `clearCategory`, `paymentById` given a copy's id act on its root (as `cashParts` does for a cash entry).

Copied decisions: `category`, `note`, `transfer` when the kept row has none; `looksRight` = `true` when the kept row has neither it nor `exclude`. Filled columns: `counterparty`, `upiId`, `reference`, `accountLast4`, `creditHint` when null on the kept row. A copy leaves its suggested groups (`leaveGroups`).

- [ ] **Step 1: Write failing tests** in `same_payment_test.dart`, through the engine facade, using `support.dart` helpers and real ingested messages where the case is about messages. Tests:
  - `linked copies count once`: two ₹450 spends → `monthSummary.spend` 45000 not 90000; one ledger entry with `copyIds == [copy]`; `isSettled()` true
  - `the kept payment fills its blanks from the copy and keeps its own values`; channels are the union
  - `undo restores both exactly`: snapshot `transactions`, `txn_events`, `user_decisions` before link and after unlink are equal
  - `undo keeps what the user changed after linking` (category changed on the kept row stays)
  - `a review-held row linked to a counted one counts`; both excluded stays out of totals
  - `kept is the split / settled / clubbed one`, `not the excluded one`, `not the hand-added one`; both tied → null and nothing written
  - `three copies, and undo of a chain`
  - `rescan keeps the link`, with a generic reading a newer bundle would retract
  - `a later email near the copy joins the kept payment`; `a second real payment keeps its own row`
  - `statement import adds nothing for the pair, and adds a second real payment`
  - `balance checks count the pair once`
  - `candidates`: same amount and direction within 7 days, nearest first; no copies, no cash parts, not itself
  - `each invalid call throws`; `category set on the copy's id lands on the kept payment`; `deleting a kept hand-added entry deletes its copy`
- [ ] **Step 2: Run** `dart test test/same_payment_test.dart` in the engine package. Expected: FAIL, undefined names.
- [ ] **Step 3: Implement** as above.
- [ ] **Step 4: Run** the new file plus `classifier_test classify_new_test incremental_classify_test linked_groups_test cross_channel_test statement_import_test balance_gaps_test cash_part_test settled_test split_share_test settlement_link_test ingest_query_count_test history_test`, then `dart analyze --fatal-infos`. Expected: all pass, no issues.
- [ ] **Step 5: Commit** `feat(engine): link two readings of one payment, with undo`

### Task 2: Payment page and picker

**Files:**
- Create: `mobile/lib/features/transaction/same_payment_sheet.dart`
- Modify: `mobile/lib/features/transaction/transaction_page.dart`, `mobile/lib/features/splits/more_sheet.dart`, `mobile/lib/l10n/app_en.arb` (then `flutter gen-l10n`)
- Test: `mobile/test/features/transaction/same_payment_test.dart`

**Interfaces:** consumes Task 1's `linkSamePayment`, `unlinkSamePayment`, `samePaymentCandidates`, `LedgerEntry.copyIds`. Produces `samePaymentCandidatesProvider` (family by txn id, re-read on `ledgerProvider`, like `groupCandidatesProvider`) and `Future<int?> showSamePaymentSheet(BuildContext context, int txnId)`.

Copy (arb keys → text): `txnSamePayment` "Same as another payment"; `txnNotSamePayment` "Not the same payment"; `samePaymentTitle` "Which one is the same payment?"; `samePaymentNone` "No other payment of this amount within 7 days."; `samePaymentPick` "Link as the same payment"; `samePaymentLinked` "Linked. Counted once."; `samePaymentUnlinked` "Both payments count again."; `samePaymentBothTied` "Both have a split, settle-up or linked group. Remove one first."

Behaviour:
- `MoreAction.samePayment` for every payment but a cash part; `MoreAction.notSamePayment` only when `copyIds` is not empty.
- Sheet rows: payee, date and time, short source label, amount; tapping the row opens the payment, a trailing 48 dp button picks it (`ValueKey('same-pick-<id>')`), following `_Candidates` in `linked_group_page.dart`. Loading, empty and error (with retry) states.
- After linking: snack with Undo (`l10n.justPaidUndo` → `unlinkSamePayment(copyId)`), and the copy's alert is dropped with the existing `_dropAlert`. A failure shows `txnSaveFailed`; an Undo failure too.
- Not the same payment: unlinks every id in `copyIds`, those in `directCopyIds` first, then the snack.
- The page finds its entry by `e.id == id || e.copyIds.contains(id)`, and uses the found entry's own id from there on.

- [ ] **Step 1: Write failing widget tests** with a real engine (`openEngine`, `pumpApp`, `shellTest` as in `test/features/transaction_test.dart`): link from the page → one row left in the ledger and the snack; Undo → two rows; Not the same payment → two rows; the page of a copy's id shows the kept payment; both tied → message and nothing linked; empty state; error and retry; cash part has no such action; 320 × 568 at text scale 2.0 in dark theme with a long payee does not overflow.
- [ ] **Step 2: Run** `flutter test test/features/transaction/same_payment_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** that file plus `test/features/transaction_test.dart test/features/cash_part_test.dart test/features/every_payment_opens_test.dart test/features/consistency_test.dart test/app/no_raw_style_test.dart`, then `flutter analyze --fatal-infos`. Expected: all pass.
- [ ] **Step 5: Commit** `feat(app): mark two payments as the same payment`

### Task 3: Docs (controller)

- [ ] DECISIONS #225 (#221 is taken by `fix/just-paid-two-months`), STATUS, ARCHITECTURE (decision kind, `same_payment.dart`), COMMON_FOOTSHOTS (a new reader of `transactions` must skip copies), TESTING_CHECKLIST.
- [ ] Full gate, final whole-branch review on Opus.
