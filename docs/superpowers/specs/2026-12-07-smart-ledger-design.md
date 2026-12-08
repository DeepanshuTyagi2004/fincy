# Smart ledger: bank coverage, self-transfers, merchants and behaviour patterns

**Date:** 2026-12-07 · **Branch:** `feat/smart-ledger` · **Decisions:** #85, #86, #87, #88

## 1. Intent

The owner installed the release build on their own phone. Monthly spend was wrong in two ways:

- Many real transactions were missing.
- Money moved between the owner's own accounts was counted as spending.

The owner wants Fincy to:

- read any Indian bank SMS,
- show which banks it supports,
- leave out self-transfers,
- categorise well-known merchants by itself,
- learn each user's habits, so that daily payments to people need no manual effort.

Example habit: a salaried user pays a different cab or auto driver every weekday morning, always a similar amount. Fincy should learn that these are rides. It should also show users the patterns it found.

Why: Fincy promises no manual entry (`PROJECT_OVERVIEW.md`). A total that misses half the payments, or counts a ₹10,000 move between the user's own accounts as spend, breaks that promise.

## 2. Evidence (the owner's phone, 2026-12-07)

The inbox was read over adb into a temporary scratch file. It was never committed and is deleted after this work. It holds 9,217 SMS.

| Finding | Number |
|---|---|
| Bank SMS dropped by the sender gate: the gate needs `XX-CODE`, but this phone shows `VMHDFCBK`, `ADHDFCBKS`, `VMCANBNK` (no hyphen) | 2,361 of 3,634 HDFC, Canara, slice and SBI SMS |
| Canara Bank transaction-like SMS read by a template | 0 of about 1,700 |
| slice (`SLCBNK`, `SLCEIT`) transaction-like SMS read | 0 of about 970 |
| HDFC transaction-like SMS read (ignoring the gate) | about 1,010 of 1,081 |
| SBI credits, MobiKwik wallet debits, card bill payments read | 0 |

Self-transfers seen:

- HDFC "Sent Rs.6000 … To Mr DEEPANSHU TYAGI".
- slice "Received Rs. 6,000 … in your A/c xx9326" on the same day.
- Canara "credited with INR 10,000.00 … from DEEPANSHU TY".
- Card bill payments: HDFC "Payment of Rs 1853 was credited to your card ending 6908" and slice "Repayment of Rs.6,177.29 received for the slice credit card".

Merchant names are noisy: `RAZ*SWIGGY`, `PYU*SWIGGY FOOD`, `RSP*SWIGGY PVT LTD FOO`, `SWIGGY LIMITED`, `SWIGGY LTD`. SMS carry no merchant category code (MCC), so merchant categories must come from a list in the app.

Patterns found in about 3,100 debits:

- Weekday 7-10am: 139 small payments to people (₹30-400, median ₹100). 75 of them went to payees seen at most twice. These look like rides.
- Weekday 5-9pm: 207 small payments to one-off payees.
- 238 Swiggy and Zomato orders, mostly 7-10pm.
- 164 quick-commerce orders (Blinkit, Zepto, Instamart), median ₹462.
- One payee about 117 times at about ₹40, mostly at 1pm. This is a lunch habit.
- 94 cases of the same payee with the same amount in 3 or more months.

## 3. Goals, non-goals, anti-goals

**Goals**

1. Read every transaction SMS from the major Indian banks, small finance banks, payments banks, wallets and card issuers. Read the long tail with a fallback marked "unsure" (#85).
2. Users on an existing install get their missed history back without reinstalling.
3. Show a supported-banks list: in onboarding before the import, after the import (with "found on your phone"), and in Profile. Include a "Request my bank" action.
4. Self-transfers and credit-card bill payments never count as spend or income (#86).
5. Categorise well-known merchants by themselves, from a list on the phone.
6. Learn behaviour patterns on the phone. Ask once, then categorise automatically (#87). Show the patterns in Insights.

**Non-goals (this branch)**

- Live SMS receiver and notification listener (milestone 3).
- iOS ingestion.
- The shared UPI ID registry (#16), and sending patterns or merchant data to the backend.
- An ML or AI classifier.
- Refund and reversal netting (`ARCHITECTURE.md` §7, still planned).

**Anti-goals** (these would make it a failure even if it "works")

- A wrong total presented as certain. Guesses carry a visible "unsure" mark or a reason (principle 3).
- Promos, failed or declined payments, mandate notices ("will be debited") or loan offers counted as spend.
- Any SMS text, or anything derived from it, leaving the phone. A bank request carries only the name the user types.
- Overwriting a user's own correction (#5).

## 4. Constraints

- No raw SMS text is stored (#6). Patterns and categories work on the stored facts only: amount, direction, time, bank, account last 4, payee, UPI ID, method.
- The engine stays pure Dart. Its pure modules never import `store/` (`ARCHITECTURE.md` §3).
- The gate rules come from the Dart bundle (#9). The native `IngestGate` mirrors them and its fixtures must stay in step.
- Coverage gates stay at 100% for the engine, the app and the backend (`CODING_RULES.md`). No device or emulator runs for verification (`CODING_RULES.md` §4).
- Google Play: SMS data is used only for the core feature on the phone (`GOOGLE_PLAY_COMPLIANCE.md`).
- UI follows `UI_RULES.md`: tokens, shared widgets, Lit edge (#80).
- Free versus premium follows #66. Automatic categorisation is free.

## 5. Approaches

**Bank coverage**

- (a) Templates only, per bank (#10 as it was). Exact, but every format without a template is missed.
- (b) A generic reader only. Reads everything, but guesses everything.
- (c) **Picked (#85):** templates for every bank where a format is known, plus a generic fallback marked "unsure".

**Self-transfers**

- **Picked (#86):** exclude without asking when there is evidence (an exact pair, the user's own name, or a card bill), with one tap to undo. The alternative was "count it and ask".

**Patterns**

- (a) Clustering or ML over time and amount: finds more, but hard to explain and to test.
- (b) **Picked (Claude's call):** named, explainable detectors (rides, regular payee, recurring, and so on). Each gives a reason in plain words. "Ask once, then automatic" (#87) needs a reason the user can say yes to.

**Merchant categories**

- **Picked (Claude's call):** a list bundled with the app, plus name cleaning and keywords. The alternative, a server lookup, would send payee names off the phone.

## 6. Design

### 6.1 Sender gate fix

- Sender codes are accepted with or without the hyphen: `VM-HDFCBK`, `VMHDFCBK`, `AD-HDFCBK-S`, `ADHDFCBKS` and `JD-SLCBNK-T` all give the code `HDFCBK` or `SLCBNK`.
- The trailing `-S`, `-T`, `-P`, `-G` (TRAI category suffix) is optional. Without a hyphen it is ambiguous: `ADHDFCBKS` could be the code `HDFCBKS`.
- So the sender check is "header prefix (2 letters) + code". The code is then looked up in the bank sender map, trying the code first and then the code with one trailing category letter removed.
- The gate keeps rejecting numeric senders (`916358740371`). Short numeric codes like `620016` stay rejected. They are not bank senders here.
- The change goes in `bundle.json` `gate.sender` and `ParserBundle`. `IngestGate.kt` follows from the bundle (#9). Gate fixtures get the new shapes.

### 6.2 Bank templates and the bank list

- The bundle gets a `banks` list. Each bank has: `id`, display name, kind (bank, small finance bank, payments bank, wallet, card), and its sender codes.
- This list feeds both the parser and the supported-banks screen, so the two cannot disagree.
- **Templates with real samples from the owner's phone:**
  - Canara: DEBITED, CREDITED, the UPI "paid thru A/C … to …", the UPI credit "from NAME; UPI:", interest and service charges.
  - slice: sent, received (two shapes), credit card spent, UPI AutoPay, card repayment.
  - HDFC: card payment credited, card payment received, UPI credit and the existing ones.
  - SBI: credit "transfer from".
  - MobiKwik: wallet debit.
- **Templates written from published formats:** ICICI, Axis, Kotak, PNB, Bank of Baroda, Union, Canara, Indian Bank, Bank of India, Central Bank, IDFC First, Yes, IndusInd, AU, Federal, IDBI, SBI Card, Paytm Payments Bank, Airtel Payments Bank, Jio Payments Bank. Each gets synthetic positive and negative fixtures (`ARCHITECTURE.md` §6).
- Formats that are not confirmed with a real SMS are marked in the bundle (`verified: false`). They parse as exact (#88).
- Every template result passes safety checks (#88): the amount is positive, below ₹1 crore and not equal to the balance in the same message, and the direction verb agrees with the template. A failed check falls back to the generic reader (6.3), marked "unsure".
- Message kinds that are not spend:
  - declined or failed,
  - "will be debited" or mandate created,
  - statement or due,
  - OTP, promos and loan offers.

  These stay `NonFinancial` and get negative fixtures, with real samples from the phone.

### 6.2a Companion SMS (Claude's call, found while planning)

Canara often sends two SMS for one UPI payment. One is "An amount of INR X has been DEBITED to your account XXX773", with no reference and no payee. The other is "Rs.X paid thru A/C XX2773 … UPI Ref …". On the owner's phone, 126 such pairs arrive within 2 minutes.

- **Marking:** templates of the first kind (no reference, no payee) are marked `companion: true` in the bundle.
- **Merge rule:** a companion event merges into another event when all of these hold:
  - same bank,
  - account digits where one is a suffix of the other (`773` and `2773`),
  - same amount and direction,
  - within 10 minutes.
- **Merge result:** it becomes one transaction, which keeps the detailed event's facts.
- **Exception:** this is a deliberate exception to "no proximity merges within one channel" (`ARCHITECTURE.md` §7). It is limited to companion templates.
- **Account identity:** accounts are compared by digit suffix everywhere, including own accounts (6.6) and the bank-accounts list, because Canara masks the same account as `XXX773` and `XX2773`.

### 6.3 Generic fallback (#85)

- It runs only when no template matches. The sender must be a known bank code, or the body must carry an account mask (`XX1234`, `*1234`, `A/c xx9326`, `card ending 6908`).
- It reads:
  - the amount (the first currency amount that is not the balance),
  - the direction (from a verb list),
  - the account last 4,
  - the payee (after to, at, from, VPA, or "trf to"),
  - the reference (UPI Ref, Ref No, UTR).
- If it cannot find a direction, the result is `Direction.unknown`, which gives `needsReview` (today's rule).
- The result carries the template id `generic` (rev 1). The ledger shows "unsure" for it. The transaction screen offers "Looks right" or "Fix".
- The existing negative classifiers run first, so promos and declines never reach the fallback.

### 6.4 History rescan after a bundle update

- When the bundle version rises, the history import runs once more over the whole inbox.
- Event identity (#59, `(inbox _id, received time)` and the fingerprint) skips messages already stored. Only missed ones are added.
- Skeleton rows for `Unknown(noTemplate)` events, re-read by `_id`, are replaced by the parsed result.
- This answers `ARCHITECTURE.md` §13 item 6 for bundle bumps.
- The user sees the existing import progress UI with "Fincy learned new bank formats. Reading your past SMS again."

### 6.5 Supported-banks screen

- **Onboarding,** after the SMS disclosure and before the import: a short list grouped by kind, with search. The title says "Make sure your bank is listed". Then Continue, and "My bank isn't listed" to request it.
- **After the import:** a "Found on your phone" section shows the banks whose sender codes appeared, with a tick.
- If the phone has SMS from bank-like senders that no bank or template covers, it shows "We saw messages from N senders we can't read yet. Request your bank". This is computed on the phone, from sender codes only.
- **Profile > Supported banks:** the same screen.
- **Request my bank:**
  - The user types a bank name.
  - It goes to `POST /v1/bank-requests`, authenticated and rate-limited (existing limiter), with `{ bankName }` only, at most 80 characters, trimmed.
  - The backend stores it with the user id and the time. A new backend module `bank-requests` with a migration, owned by the existing patterns.
  - Offline: the app says it could not send and keeps nothing.

### 6.6 Self-transfers and card bills (#86)

**A new ledger class `transfer`.**

- It is excluded from spend, income, the week card, budgets and Insights.
- Budgets switch from `direction == debit` to `ledgerClass == spend`.
- It shows in the transaction list with a "Self-transfer" or "Card bill" label.

**Own accounts** are each `(bank, last 4)` seen in a parsed SMS. Accounts are derived, not stored separately.

**Detection rules (pure, in a new engine module):**

1. **Pair.**
   - A debit from own account A and a credit to own account B (B ≠ A).
   - Same amount.
   - Within 30 minutes, or sharing a UPI reference.
   - Both become `transfer`, linked.
   - With several candidates, the closest in time wins, 1:1.
2. **Own name.**
   - The payee (debit) or the sender name (credit) matches the user's own name.
   - Normalise both: upper case, drop titles (MR, MRS, MS, SHRI), collapse spaces.
   - It matches when every token of the user's first and last name prefixes the payee's tokens in order. This allows truncation (`DEEPANSHU TY`).
   - The user's name comes from the app's user name (`lib/app/user_name.dart`). It is passed to the engine. Without a name, this rule is off.
3. **Card bill.**
   - Template kinds `card_payment` (the credit on the card side) are `transfer`.
   - A debit whose payee is a known card issuer or bill app is `transfer`: CRED, a bank card-payment VPA, or "SLICE SMALL FINANCE BANK" paid from another bank.
   - Card purchases stay spend.
4. **User decision.**
   - "Not a self-transfer" (undo) and "Mark as self-transfer" are user decisions.
   - They win over rules 1-3 (#5) and survive a re-parse or rescan.

The class is re-derived whenever an event arrives or changes within the pair window, so the order of arrival does not matter (`ARCHITECTURE.md` §7 rule). The builder decides where it is stored. It needs one writer and must survive a rescan.

### 6.7 Merchant directory and categories

- A new bundled asset `mobile/assets/parser/merchants.json` holds about 250 Indian brands and services. Each entry has: id, display name, category, name aliases, and UPI handle hints (`swiggy`, `zomato`, `blinkit` …).
- It covers:
  - food delivery and restaurants,
  - quick commerce and groceries,
  - shopping,
  - rides and metro (Uber, Ola, Rapido, Namma Yatri, DMRC),
  - travel (IRCTC, MakeMyTrip, airlines),
  - fuel (IOCL, HPCL, BPCL, Shell),
  - telecom and utilities (Jio, Airtel, Vi, electricity, gas),
  - subscriptions (Netflix, JioHotstar, Spotify, YouTube, Google Play, Apple),
  - entertainment (District, BookMyShow, PVR),
  - health (Apollo, 1mg, PharmEasy),
  - investments (Groww, Zerodha, mutual funds),
  - insurance.
- **Name cleaning:**
  - Strip payment-gateway prefixes (`RAZ*`, `PYU*`, `RSP*`, `PAYU*`, `CCA*`, `BDSK*`, `CF*`, `PAYTM*`, `PHONEPE*` …).
  - Strip company suffixes (LTD, LIMITED, PVT, PRIVATE, INDIA, MARKETPLACE, FOOD and digits).
  - Strip punctuation.
  - Then match by alias prefix.
- **Keyword fallback for unknown shops:**
  - HOTEL, CAFE, DHABA, RESTAURANT, FOODS give food.
  - KIRANA, VEGETABLE, GENERAL STORE, MART give groceries.
  - MEDICAL, CHEMIST, PHARMA give health.
  - PETROL, FUELS, FILLING give fuel.
- New category keys `health` and `investments` join `kCategories`, with labels and icons. Investments count as spend, like any other category (Claude's call, for review).
- **Category precedence, highest first:**
  1. per-transaction user decision,
  2. user payee rule (existing `CategoryRule`),
  3. transfer class,
  4. merchant directory,
  5. confirmed pattern (6.8),
  6. keyword,
  7. `other`.

  Each result keeps its reason (provenance), for example "Swiggy · food delivery" or "Matches your weekday morning rides".

### 6.8 Behaviour patterns (#87)

A pure engine module `patterns/` runs detectors over the ledger facts of the last 6 months. Each detector returns pattern candidates. A candidate has:

- kind,
- a match rule (weekday set, hour range, amount range, payee scope),
- suggested category,
- evidence counts,
- example transaction ids.

**Generic for every user.** No detector encodes the owner's own habits.

- Windows, amount bands and payee sets are learned from each user's own ledger, using percentiles of that user's clusters.
- Fixed numbers below are only minimum-evidence floors.
- The owner's SMS (read with the owner's permission, 2026-12-07) is used during development only, to check formats and tune the floors.
- It is never committed. Test fixtures are synthetic, written in the same formats with made-up names, accounts and references.

Detectors (thresholds go in one policy object, tested):

| Detector | Rule (starting values) | Suggests |
|---|---|---|
| Rides | P2P payments (no merchant match), same weekday set, a 3-hour window in the morning or evening, amounts in the user's own band (10th-90th percentile of that cluster), mostly new payees (seen at most 2 times), at least 8 payments over at least 3 weeks | transport |
| Regular payee | The same P2P payee at least 8 times, amount spread within 50% of the median, a typical hour | ask the user (food if 11-15h and under ₹200) |
| Recurring | Reuse `recurring.dart` (3 or more months, within 10%) | rent or subscriptions by amount and payee kind |
| Food delivery habit | Food-delivery merchants: orders per week, peak hours | insight only |
| Quick-commerce habit | Orders per week, typical basket | insight only |
| Weekday vs weekend, time of day | Share of spend by day part | insight only |

**Lifecycle**

- Candidate, then shown, then confirmed or dismissed.
- On "Yes", the match rule is stored as a user decision with source `pattern`. From then on, matching P2P payments get the category with the reason and an undo.
- On "Not this", the candidate is dismissed and not shown again for 60 days, or until its evidence doubles.
- Patterns never touch merchant payments or transfers. They apply only below the merchant directory in 6.7.

**Insights "Your patterns" section**

- One card per pattern, in plain words. For example: "Weekday morning rides: 75 payments, usually ₹80-150, between 8 and 10am".
- Each card shows its status: "Needs your OK" with Yes / Not this, or "Auto-categorising" with Turn off.
- Insight-only patterns show their facts.
- Free tier (Claude's call, for review). Automatic categorisation is free under #66.

The same prompt also shows once on Home as an inbox item when a new candidate appears.

### 6.9 Settled after the builder check (Claude's calls, for review)

1. **User decisions store is built in this branch.**
   - The planned `user_decisions` table (`ARCHITECTURE.md` §8, the tables list) does not exist yet. It is built here with the minimum kinds:
     - per-transaction category,
     - per-transaction transfer override (is / is not a self-transfer),
     - "looks right" for an unsure row.
   - A pattern confirmation, dismissal or turn-off is the user's decision too. It is stored as the candidate's status in `pattern_candidates` (item 9), so the rule and its decision stay in one row.
   - The existing `CategoryRule` stays the payee rule.
   - Decisions are keyed by transaction id and survive a rescan (6.4 never changes an existing transaction id).
2. **Derived overlay, not a rewrite of `ledgerClass`.**
   - The stored `ledgerClass` stays the ingest result.
   - A new `txn_classification` table holds per transaction:
     - the effective ledger class (it can be `transfer`),
     - the category,
     - the reason and confidence,
     - the transfer link id.
   - It has one writer, the classifier and transfer linker. Each run re-derives the affected rows within the pair window.
   - The ledger read merges transaction, classification and user decision in one place, the `v_ledger` idea from #38.
   - `LedgerClass.transfer` is added, so every exhaustive switch must handle it.
   - Budgets (`budgets.dart:86`, today `direction == debit`) move to the effective class `spend`.
3. **Unsure.**
   - A row is unsure when its source event's template id is `generic` and no "looks right" decision exists. It is read through the existing source-event to transaction link, so no new column is needed.
   - `Direction.unknown` fallback rows stay `needsReview`, out of totals.
   - Directed fallback rows count.
   - Home hero shows a small "N unsure" chip when N > 0. It opens the list filtered to unsure rows.
4. **Rescan.**
   - The rescan adds new events. It also turns skeletons (`Unknown(noTemplate)`, which have no transaction row) into parsed events.
   - Already-parsed events are left as they are, so existing transaction ids, edits, splits and budgets are untouched.
   - The bundle version last scanned is stored in `Cursors` (key `bundle_version`).
   - An unfinished first import simply continues with the new bundle.
   - The rescan runs once after it.
5. **Categories `health` and `investments`.**
   - These are added in the app (`kCategories`, labels, icons) and in the backend registry: the entity list and a migration widening the `registry_votes.category` check.
   - The category set is not part of the Pigeon contract.
6. **Own name.**
   - Rule 2 needs a name with at least two tokens of 3+ letters each. A one-word name turns the rule off, because "RAJ" would match "RAJESH GENERAL STORE".
   - The engine gets the name on each classification run, so a name change re-derives.
7. **Bank requests (backend).**
   - It follows the `registry` module layout.
   - Each request is stored as typed text (trimmed, at most 80 characters) plus a lower-cased, space-collapsed copy for counting.
   - Limit: 5 per user per day, on top of the existing limiter.
   - Rows are deleted in `cleanupDeletedAccount`.
   - One line goes into the privacy page draft and `SECURITY.md`.
8. **Gate and bundle.**
   - The bundle version rises.
   - The new `banks` key and the widened `gate.sender` go through the existing bundle fingerprint and handshake. Kotlin `IngestGate` and the gate fixtures change in the same branch.
   - The sender pattern stays "2-letter header + 3-9 character code + optional category letter, with or without hyphens, at least one letter". This is no wider in kind than today: promos from such senders are still dropped by the parser's classifiers.
   - "Senders we can't read yet" comes from a new `IngestStats` counter keyed by sender code. It is bumped when a message passes the gate and the transaction-verb check but no bank map entry or template matches. Sender codes only, on the phone.
9. **Pattern runs.**
   - Detectors run after each import or catch-up batch and when Insights opens if the ledger changed since the last run.
   - Results are cached in a `pattern_candidates` table.
   - A candidate's identity is its kind plus coarse buckets: the weekday set, the window start hour, and the amount band rounded to ₹50. Dismissals (60 days or until the evidence doubles) stay stable when thresholds move.
10. **History window.** Detectors use all history on the phone for every user. Using a pattern to categorise is automatic categorisation, which is free under #66.
11. **Merchant list tests.** The about 250 entries are checked by one data-driven test: the schema, no duplicate aliases, a known category, and each alias matching its own sample.

## 7. Left to the builder

- The schema v4 migration details (tables in 6.9).
- Exact template regexes and the fixture set.
- The exact detector thresholds, within the policy object.
- The screen layouts, within `UI_RULES.md` and existing components.
- Splitting the work into tasks and waves.

## 8. Docs to update with the code

- `ARCHITECTURE.md`: §2, §6 (gate, fallback, rescan), §7 (transfer pairing), §8 (levels built), the tables list, and §13 item 6.
- `COMMON_FOOTSHOTS.md`: the hyphenless sender trap.
- `REVIEW_CHECKLIST.md` and `TESTING_CHECKLIST.md`: new bank template, merchant entry, detector.
- `GOOGLE_PLAY_COMPLIANCE.md`: the bank request (user-typed, no SMS data).
- `STATUS.md`.
