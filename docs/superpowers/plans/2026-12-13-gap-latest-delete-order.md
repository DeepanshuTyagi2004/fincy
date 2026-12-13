# Latest gap, delete entry, Just paid order — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** three owner requests from the device check of 2026-12-13: Just paid newest to oldest (#200), balance gaps going forward and the newest only (#201), and deleting a hand-added entry (#202).

**Spec:** the decisions #200, #201 and #202 in `docs/DECISIONS.md` are the spec (short design approved by the owner in chat on 2026-12-13). Background: `docs/superpowers/specs/2026-12-13-missed-money-design.md` (gaps, manual entries).

**Tech:** pure-Dart engine `mobile/packages/fincy_engine`, Flutter app `mobile/` (Riverpod, go_router).

## Global Constraints
- Read `docs/CODING_RULES.md`, and `docs/UI_RULES.md` for app code. UI: tokens only (no raw numbers except 0, 1, infinity in `lib/features`/`lib/widgets`), ARB strings (`mobile/lib/l10n/app_en.arb`, then `flutter gen-l10n`), `FincyCard`, `showFincySnack`, confirmations as dialogs (#75).
- Feature-level tests, extend the existing test file; real in-memory engine; fake only platform channels and the clock. 100% line coverage for app and engine.
- Clock from the injected clock only. Times stored UTC, shown IST.
- A "hand-added entry" is a ledger row with no source events (`LedgerEntry.isManual`, engine `channels.isEmpty`).
- Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

---

### Task 1: Just paid newest to oldest (#200)

**Files:** `mobile/packages/fincy_engine/lib/src/classify/category_questions.dart` (~:140-165, the `recent` / `rest` / `later` ordering); test `mobile/packages/fincy_engine/test/category_questions_test.dart`; docs that state the #142 order (grep `#142` and "biggest first" in `docs/`, e.g. `UI_RULES.md` §4e, `ARCHITECTURE.md`) updated to #200.

- [ ] Failing test `cards are newest to oldest by the payee's latest unsorted payment`: payee A latest payment 2 days ago (₹50), payee B 20 days ago (₹5,000), payee C 1 hour ago (₹10) → order C, A, B. Test `put-off cards stay last`: a "Later" card on today's payee comes after a 30-day-old payee. Update or remove the existing tests that assert the #142 "biggest total first" order.
- [ ] Implement: one list sorted by the payee's latest unsorted payment time, newest first (ties: higher ledger id first); the `later` group keeps its current internal order and stays after all others. Remove the now-unused split into `recent`/`rest` and the 7-day constant if nothing else uses it.
- [ ] Run `dart test test/category_questions_test.dart` and the app's Just paid tests (`cd mobile && flutter test --timeout 60s test/features/sorting test/features/home_test.dart`) → PASS. Commit `feat(sorting): just paid newest to oldest (#200)`.

### Task 2: Balance gaps going forward, newest only (#201)

**Files:** engine `lib/src/engine.dart` (`balanceGaps`, `takeUnnotifiedBalanceGaps`, `dismissBalanceGap`), `lib/src/reconcile/balance_gaps.dart` if needed, cursor names in `lib/src/store/database.dart`; app `mobile/lib/features/balance/balance_gaps.dart`, `balance_checks_page.dart`, `mobile/lib/features/home/home_page.dart` (gap notice), `mobile/lib/features/alerts/payment_alerts.dart` only if its use changes; tests `test/balance_gaps_test.dart` (engine), `mobile/test/features/balance_checks_test.dart`, `mobile/test/features/alerts/payment_alerts_test.dart`.

Behaviour (exact):
- **Going forward:** a cursor `balanceGapsSince` (UTC millis) is set the first time `balanceGaps` or `takeUnnotifiedBalanceGaps` runs on a phone, to `now`. A gap counts only if its `to` (S2 time) is at or after that moment. History found by the first re-read is never shown. A wipe clears cursors, so a fresh start sets it again.
- **Newest only:** `balanceGaps` returns at most one gap: the newest open gap (latest `to`, then highest `toEventId`), and only if its `toEventId` is at or above a floor cursor `balanceGapFloor`. Whenever it returns a gap, the floor rises to that gap's `toEventId`. So once the newest gap is added (closed) or dismissed, older gaps stay hidden; a newer gap shows.
- `takeUnnotifiedBalanceGaps` follows the same rules (returns at most the one newest gap), so the alert and the notice always name the same gap.
- App: Home shows that one gap, no "+N more" link; the Balance checks page shows the same single gap with Add it, Not now and Import statement, and its empty state when there is none. Remove now-dead UI and strings.

- [ ] Failing engine tests: `history before the feature started is never shown` (gaps in SMS dated before the first call → none; a new gap after → shown); `only the newest gap is shown` (two open gaps → the newer one); `after the newest is dismissed, an older one does not come back`; `after the newest is closed by an added entry, an older one does not come back`; `a newer gap shows after the floor`; `the alert names the same single gap`. Update the existing gap tests that expect several gaps.
- [ ] Failing app tests: Home shows one gap and no "+N more"; Balance checks lists one gap.
- [ ] Implement; run `dart test test/balance_gaps_test.dart test/statement_import_test.dart`, `cd mobile && flutter test --timeout 60s test/features/balance_checks_test.dart test/features/alerts/payment_alerts_test.dart test/features/home_test.dart test/app/no_raw_style_test.dart` → PASS. Update `docs/ARCHITECTURE.md` (gap rules) briefly. Commit `feat(balance): show the newest gap, going forward (#201)`.

### Task 3: Delete a hand-added entry (#202)

**Files:** engine `lib/src/engine.dart` (new facade method), store helpers in `lib/src/store/database.dart` if needed; app `mobile/lib/features/transaction/transaction_page.dart` (`_more`, ~:163), the More sheet (`showMoreSheet` / `MoreAction`), `app_en.arb`; tests `test/engine_additions_test.dart` (engine), `mobile/test/features/transaction_test.dart`.

**Interfaces:**
```dart
enum DeleteEntryResult { deleted, notManual, hasSplit }
Future<DeleteEntryResult> deleteManualEntry(int txnId);
```
- `notManual` when the row has any source event (never deletes message-made rows). `hasSplit` when the row carries a split (its `splitShare` decision, or a settlement link) — nothing is deleted. `deleted`: removes the transaction and everything keyed to it (classification, user decisions, payment prompts, question snoozes, linked-group membership and any group left with fewer than 2 members, settlement links) in one db transaction, then reclassifies. Category rules created by the add stay (they are rules for the label, not for this row).
- App: the More sheet shows "Delete entry" only for a hand-added entry. Tap → a confirm dialog ("Delete this entry? It is removed from every screen and total." Delete / Cancel) → on `deleted`: leave the page, snack "Entry deleted". On `hasSplit`: dialog "Delete its split first" with a button to open the split. The payment alert for that row (if any) is cancelled through the existing alert sync.

- [ ] Failing engine tests: `deletes a hand-added entry and everything about it` (add income and expense entries, categorise, link to a group; delete → gone from ledger, month summary, linked groups; a group left with one member is removed); `never deletes a message-made row` (SMS row → notManual, still there); `an entry with a split is kept` (split share decision → hasSplit); `an "Add it" entry with bank and account can be deleted and its gap comes back only if still newest`.
- [ ] Failing app tests: More shows "Delete entry" for a hand-added entry and not for an SMS row; confirm → page closes, snack, row gone from Transactions; cancel keeps it; split case shows the "delete its split first" dialog.
- [ ] Implement; run `dart test test/engine_additions_test.dart test/balance_gaps_test.dart`, `cd mobile && flutter test --timeout 60s test/features/transaction_test.dart test/app/no_raw_style_test.dart` → PASS. Commit `feat(transaction): delete a hand-added entry (#202)`.

## After the last task (controller)
Full gate (`npm run analyze && npm test`), a whole-branch review, STATUS, merge to `main`, install on the phone, push.

### Task 4: slice emails keep the payee (owner report 2026-12-13)

Owner: slice payments that came from Gmail show "UPI payment · slice" though the email names the other person. The bundled slice email templates (`slice_email_upi_debit`, `slice_email_upi_credit`, `slice_email_card_upi_spent`) only match `To|From <name> RRN <ref>`; the real layout is not known (no sample), so the generic reader takes the mail and finds no payee.

**Files:** `mobile/assets/parser/bundle.json` (the three slice email templates, version +1), `mobile/packages/fincy_engine/test/fixtures/email.json`, `test/email_ingest_test.dart` (or the email fixture test), maybe `lib/src/parse/generic.dart` payee patterns for labelled email fields.

- [ ] Failing fixtures (synthetic) for each slice email kind (debit, credit, card UPI spend) in these layouts, each expecting the payee: (a) the current `To NAME RRN 123…`; (b) `To: NAME` then `UPI ID: x@y` then `RRN: …` on separate lines; (c) `Paid to` / `Sent to` / `Received from` label, colon optional, name on the same or the next line; (d) `Beneficiary` / `Payee` label; (e) the date or `Ref No` / `UTR` / `UPI Ref` line after the name instead of `RRN`. Plus a negative: a slice promo/statement mail with `To` stays non-financial or unread.
- [ ] Widen the three templates (keep one template per kind; the name ends at a newline, `UPI ID`, `RRN`, `Ref`, `UTR`, `Transaction`, `on <date>` or a double space) and keep the #88 safety checks. Bump the bundle `version` so Gmail mail is re-read (`emailNeedsRescan`) and SMS rescan runs.
- [ ] Also: the generic reader's payee for email reads `To:`/`Paid to:`/`Received from:` labelled fields (only if a template cannot cover a case; prefer templates).
- [ ] Run `dart test test/email_ingest_test.dart test/parser_test.dart test/sms_corpus_test.dart test/robust_parse_test.dart` → PASS. Commit `fix(parse): slice emails keep the payee`.
