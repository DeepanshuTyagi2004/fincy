# Robust bank SMS reading (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A bank SMS that reports a payment is read whatever the bank's wording, even with no template for it, so no bank and no user loses payments because of one unfamiliar word.

**Root cause (2026-12-11, found on the owner's phone):** the HDFC SMS "INR 93,089.00 deposited in HDFC Bank A/c XX6033 … for NEFT Cr-… Avl bal INR 93,160.80" was dropped as `NonFinancial(balanceOnly)`. `Parser._read` tries templates and the generic reader (#85) only when the bundle's `classifier.transactionVerb` matches. That list has eight wordings (debited, credited, sent, spent, withdrawn, received, paid thru, successfully paid, credit card transaction of), and "deposited" is not one of them. A second, separate verb list in `parse/safety.dart` (`_creditVerb`) does include "deposited". The two lists disagree, and the gate list is narrow, so any bank that writes "deposited", "transferred", "added", "Cr"/"Dr", "purchase", "txn", "withdrawal" and so on loses those payments for every user.

**Architecture:**
- One money vocabulary in the bundle, `classifier.creditWords` and `classifier.debitWords`. The gate, `verbDirection` and the generic reader all use it.
- The SMS gate becomes structural: a bank sender, plus an amount that is not the quoted balance, plus a word from the vocabulary, means a transaction. Templates are tried, then the generic reader.
- Balance-only now means the only amount in the message is the balance.
- A large realistic corpus test guards every change.
- The bundle version is bumped, so every phone re-reads its old SMS automatically (`bundleNeedsRescan`).

**Spec:** owner, 2026-12-11: "this is too fragile for other bank sms as well, we need to devise a solution for this, so that other banks does not create this problem for different users". The details are Claude's calls in autonomous mode (decision #164).

## Global Constraints

- Templates stay first and unchanged. The generic reader is the safety net, and its rows stay "unsure" (#85: `genericTemplateId`; consumers treat them as unsure).
- Privacy is unchanged (#6, #7): no raw text is stored and no SMS data leaves the phone.
- Every existing parser fixture keeps its result. Changing an existing expectation needs a stated reason in the report.
- Corpus fixtures use fake names and fake account numbers only.
- Coverage: 100% for the engine.
- Bump `bundle.json` `version` once.

## Review Focus

1. Negatives must stay negative: OTP messages, promos ("cashback credited on your next…"), due reminders, "will be debited"/"will be credited", declined or failed, balance-only ("Avl Bal Rs X as on …"), mandate set-up, loan ads.
2. "Avl bal" or "Bal" amounts are never read as the transaction amount when a separate transaction amount exists.
3. "Cr"/"Dr" as abbreviations ("NEFT Cr-", "Rs 500 Dr", "a/c … Cr.") count as words; "Cr" inside a word ("Credit", "Crore") does not double-count, and "Rs 1 Cr" (crore) is not a credit.
4. A message naming both directions ("debited from A/c X and credited to A/c Y", self-transfers) reads as direction unknown, so the row is unsure and not counted.
5. Old dropped SMS come back after the update through the rescan, and dedup merges them with the email or notification row already there (no duplicate payments).

---

### Task 1: One vocabulary, a structural gate, the generic reader on every money SMS

Done after the HDFC NEFT template fix (branch `fix/hdfc-neft-credit`), in the same worktree.

**Files:**
- `mobile/assets/parser/bundle.json`:
  - new `classifier.creditWords` and `classifier.debitWords` (lists of regex fragments);
  - `transactionVerb` is removed or derived from them, whichever the loader makes cleaner;
  - bump `version`.
- `packages/fincy_engine/lib/src/parse/{bundle.dart,parser.dart,safety.dart,generic.dart}`.
- Tests:
  - new `packages/fincy_engine/test/fixtures/sms_corpus.json`;
  - new `test/sms_corpus_test.dart`;
  - the existing parser and safety tests.

**Interfaces:**
- `verbDirection(text)` uses the bundle vocabulary; pass the bundle or the lists in, and do not keep a second copy in `safety.dart`.
- The gate in `Parser._read` for SMS: a money word plus `_firstAmount` not equal to `balanceIn(text)` means try the templates and then `_readFallback`. Otherwise `_nonTransactionKind`.
- `_nonTransactionKind` returns `balanceOnly` only when no non-balance amount exists.

- [ ] Vocabulary (whole words, case-insensitive). The final list is yours, guided by the corpus.
  - Credit: credited, deposited, received, added, refunded, refund, reversed, reversal, cashback received, "Cr" as a token (including "Cr-" and "Cr."), "credit of", "transferred to your", "money received".
  - Debit: debited, withdrawn, withdrawal, spent, sent, paid, "payment of", purchase, purchased, "txn of", "transaction of", "Dr" as a token, "debit of", "used for", "transferred from your", auto-debit, autopay, NACH, ECS, charged.
  - Keep today's special cases: "paid you", "sent you", and the credit-card bill "paid … credit card".
- [ ] Generic counterparty patterns: add "NEFT/IMPS/RTGS Cr-<IFSC>-<NAME>-", "by <NAME>", "Info: <NAME>", "from VPA <id>", "for UPI-<NAME>-", "towards <NAME>". The existing own-account guard (`_ownAccount`) still applies.
- [ ] Corpus. Write about 150 realistic SMS in today's Indian bank formats, covering at least 25 issuers:
  - SBI, HDFC, ICICI, Axis, Kotak, PNB, BoB, Canara, Union, IDFC FIRST, Yes, IndusInd, AU, Federal, IDBI, BOI, Central Bank, Indian Bank, UCO, Paytm Payments Bank, Airtel Payments Bank, Jio, Fi/Federal, Jupiter, slice, and the card issuers;
  - UPI debit/credit, NEFT/IMPS/RTGS credit, ATM withdrawal, card purchase, autopay/NACH, refund/reversal, salary credit;
  - about 40 negatives from Review Focus 1.

  Each fixture holds the sender, body, the expected kind (`Parsed`, or `NonFinancial` and its kind), and for `Parsed`: amount, direction, and last4 when present. Use the existing `sms.json` fixture shape if it fits.

  The test reports the pass rate and fails on any mismatch. Tune the vocabulary until everything passes, without loosening the negatives.
- [ ] Review Focus 2–5 tests:
  - balance vs amount;
  - "Rs 1 Cr";
  - both directions;
  - an engine-level test: an SMS dropped under the old bundle is read after a version bump, and dedups with an existing email row for the same amount, account and time, giving one entry with both channels. Find the existing rescan and dedup test harness.
- [ ] Run the engine `dart test`, the coverage gate (100%) and `flutter analyze`.
- [ ] Docs:
  - COMMON_FOOTSHOTS: "two verb lists disagreed; the SMS gate dropped money SMS before the generic reader";
  - ARCHITECTURE: the parse flow;
  - TESTING_CHECKLIST: add a bank wording = add a corpus fixture first.
- [ ] Commit.
