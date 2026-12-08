# Smart Ledger Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fincy reads SMS from all Indian banks, keeps self-transfers and card bills out of spend, categorises known merchants and learned habits by itself, and shows which banks it supports and which patterns it found.

**Architecture:**
- The engine (pure Dart, `mobile/packages/fincy_engine`) gains:
  - a wider sender gate,
  - a bank list and about 30 templates,
  - template safety checks,
  - a generic fallback reader,
  - a companion-SMS merge,
  - a classification overlay (`txn_classification`) with one writer (`classifyAll`) that applies user decisions, transfers, the merchant list, confirmed patterns and keywords,
  - a pattern detector module,
  - a one-time rescan after a bundle update.
- The app (`mobile/lib`) reads the overlay through `LedgerEntry` and adds:
  - the supported-banks screen,
  - transfer and unsure UI,
  - Insights "Your patterns".
- The backend gains `POST /v1/bank-requests` and two new categories.

**Tech Stack:** Dart 3 / Flutter, Drift (SQLite3MultipleCiphers), Riverpod, GoRouter, Kotlin (Android gate), Express 5 + MikroORM 7 + zod + Vitest (backend).

**Spec:** `docs/superpowers/specs/2026-12-07-smart-ledger-design.md` (decisions #85-#88). Read it before any task.

## Global Constraints

- No raw SMS text is stored or sent anywhere. Fixtures are synthetic, with made-up names, accounts and references. Never copy text from a real inbox.
- Engine pure modules (`domain`, `privacy`, `parse`, `reconcile`, `ingest`, and the new `classify`, `patterns`) never import `/store/`, `/pipeline/` or `package:drift`. `test/architecture_test.dart` enforces this, and the new folders are added to `_pureDirs` in Task 7.
- Coverage stays 100% for the engine and the app (`tool/check_coverage.dart` in each) and the backend (Vitest gate).
- Checks from the repo root: `npm run analyze`, `npm run typecheck`, `npm test`. Do not launch an emulator, simulator, device or the app (`docs/CODING_RULES.md` §4).
- UI follows `docs/UI_RULES.md`:
  - tokens only,
  - `FincyCard` for every box,
  - all copy in `lib/l10n/app_en.arb`,
  - five states per data screen,
  - works at 200% text scale.
- Money is integer paise (`Paise`). ₹1 = 100 paise.
- User decisions outrank every rule (#5). A rescan never changes an existing transaction id.
- Safety check limits (#88): amount > 0, amount < ₹1 crore (`Paise(1000000000)`), amount != balance in the same message, and the template direction must agree with the verb.
- Pattern dismissal: 60 days, or until evidence doubles. Ride window: 3 hours. Amount band: 10th-90th percentile. Minimum 8 payments over 3 ISO weeks.
- Companion merge window: 10 minutes. Transfer pair window: 30 minutes. Name matching needs at least 2 name tokens of 3+ letters.
- Bank request: `bankName` trimmed, 2-80 characters, 5 per user per day.
- Commit only after the owner says so (ask before the first commit of the run).

## Review Focus

1. **A promo or failed or declined message from a bank sender that contains "debited".** For example: "your account will be debited", "UPI txn … failed", "TXN DECLINED", "has requested money … will be debited". It must never become spend. Pinned in Task 3.
2. **Hyphenless numeric short codes (`JD620016`) and personal numbers.** They must still be rejected by both the Dart and the Kotlin gate. Pinned in Task 1.
3. **The same payment as two SMS from one bank** (the Canara companion pair), in either arrival order, including during a newest-first backfill. It must give one transaction with the detailed facts. Pinned in Task 6.
4. **A user who types a one-word or nickname name.** It must never mark ordinary payees as self-transfers. Pinned in Task 8.
5. **A user's undo or category fix.** It must survive a later import, a rescan and a pattern confirmation. Pinned in Task 10 and Task 11.

---

## File Structure

Engine (`mobile/packages/fincy_engine/lib/src/`):

- `parse/bundle.dart` (modify): `banks`, template `kind`/`companion`/`verified`, the `notCompleted` classifier list.
- `parse/banks.dart` (create): `BankInfo`, `BankKind`, sender-code resolution.
- `parse/safety.dart` (create): #88 checks.
- `parse/generic.dart` (create): the fallback reader.
- `parse/parser.dart` (modify): code resolution, the `notCompleted` kind, safety, fallback.
- `parse/outcome.dart` (modify): new `NonFinancialKind.notCompleted`.
- `classify/merchants.dart` (create): name cleaning, directory match, keywords.
- `classify/transfers.dart` (create): pair, own-name and card-bill rules (pure).
- `classify/classifier.dart` (create): precedence; one result per transaction (pure).
- `patterns/patterns.dart` (create): detectors, rules and identities (pure).
- `store/tables.dart`, `store/database.dart` (modify): schema v4.
- `pipeline/ingest.dart` (modify): companion merge, rescan upgrade, unread-sender counter.
- `pipeline/history.dart` (modify): rescan pass, `classifyAll` at run end.
- `pipeline/classify_all.dart` (create): the single writer of `txn_classification` and `pattern_candidates`.
- `engine.dart` (modify): new API surface. `fincy_engine.dart` (modify): exports.

Assets (`mobile/assets/parser/`): `bundle.json` (v2), `gate_fixtures.json`, new `merchants.json`. The engine gets `merchants.json` the same way it gets `bundle.json` (a `merchantsJson` string in `FincyEngine.open`).

App (`mobile/lib/`):

- `app/categories.dart`.
- `features/banks/supported_banks_page.dart` (create), `features/banks/bank_request.dart` (create).
- `features/onboarding/onboarding_flow.dart`, `app/auth/auth_state.dart` (new step).
- `features/transaction/transaction_page.dart`, `features/splits/more_sheet.dart`.
- `features/home/hero_card.dart`, `features/home/home_page.dart`.
- `features/insights/patterns_section.dart` (create), `features/insights/insights_page.dart`.
- `app/import_controller.dart` (rescan), `app/engine_user_name.dart` (create).

Backend (`backend/src/`):

- `modules/bank-requests/bank-request.entity.ts`, `modules/bank-requests/bank-requests.routes.ts`.
- Migrations `Migration20261207000100_bank_requests.ts` and `Migration20261207000200_registry_categories.ts`.
- `modules/registry/registry.entity.ts`, `modules/wiring.ts`, `http/v1.ts`, `db/orm.ts`.

Tasks 1-12 are sequential (they share `bundle.json`, `engine.dart` and the schema). Task 13 (backend) is independent and may run in parallel with any task. Tasks 14-17 need Tasks 1-12.

---

### Task 1: Sender gate without hyphens and the bank list

**Files:**
- Create: `lib/src/parse/banks.dart`
- Modify: `lib/src/parse/bundle.dart`, `lib/src/parse/parser.dart:18-22`, `mobile/assets/parser/bundle.json`, `mobile/assets/parser/gate_fixtures.json`, `lib/fincy_engine.dart`, `lib/src/engine.dart`
- Test: `test/parser_test.dart`, `test/gate_policy_test.dart`, `mobile/android/app/src/test/kotlin/com/fincy/fincy/IngestGateTest.kt` (fixtures only; Kotlin code unchanged)

**Interfaces:**
- Produces:
  - `enum BankKind { bank, smallFinanceBank, paymentsBank, wallet, card }`
  - `final class BankInfo { const BankInfo({required String id, required String name, required BankKind kind, required List<String> senders, required bool verified}); }`, exported.
  - `ParserBundle.banks` (`List<BankInfo>`, public).
  - `String? resolveBankCode(String rawCode, Map<String, BankInfo> bySender)`: returns the matching sender code. It tries the raw code first, then the code without its last letter.
  - `BankInfo? bankForSender(String sender)` on `Parser` (`@internal`).
  - `FincyEngine.supportedBanks` (`List<BankInfo>`).
- Bundle `version` becomes 2.

- [ ] **Step 1: Write the failing tests**

`test/gate_policy_test.dart`:

```dart
test('senders with or without hyphens pass; numeric codes do not', () {
  final gate = GatePolicy.fromBundle(loadBundle());
  final body = RawText('Rs.250.00 debited from a/c XX1234');
  for (final s in ['VM-HDFCBK', 'VMHDFCBK', 'AD-HDFCBK-S', 'ADHDFCBKS', 'JD-SLCBNK-T', 'VMCANBNK']) {
    expect(gate.admits(s, body), isTrue, reason: s);
  }
  for (final s in ['JD620016', '916358740371', '+919999900000', 'HDFCBK']) {
    expect(gate.admits(s, body), isFalse, reason: s);
  }
});
```

`test/parser_test.dart`:

```dart
test('a hyphenless sender resolves to its bank code', () {
  final parser = Parser(loadBundle());
  expect(parser.bankForSender('ADHDFCBKS')?.id, 'hdfc');
  expect(parser.bankForSender('VMCANBNK')?.id, 'canara');
  expect(parser.bankForSender('JD-SLCEIT-S')?.id, 'slice');
  expect(parser.bankForSender('AD-ZZZZZZ'), isNull);
});
test('the bundle lists banks with unique sender codes', () {
  final banks = loadBundle().banks;
  expect(banks.length, greaterThanOrEqualTo(25));
  final codes = [for (final b in banks) ...b.senders];
  expect(codes.toSet().length, codes.length);
});
```

Add 6 entries to `gate_fixtures.json`, mirroring the sender lists above (`admit` true/false). The Kotlin test `fixtures agree with the Dart gate` then covers Android.

- [ ] **Step 2: Run the tests and see them fail**

Run: `cd mobile/packages/fincy_engine && dart test test/gate_policy_test.dart test/parser_test.dart`
Expected: FAIL. `VMHDFCBK` is not admitted, and `bankForSender` is undefined.

- [ ] **Step 3: Implement**

In `bundle.json`:

- Set `"version": 2`.
- Set `classifier.bankSender` to `^[A-Z]{2}-?((?=[A-Z0-9]*[A-Z])[A-Z0-9]{3,9})(?:-[A-Z])?$`.
- Add a top-level `banks` array. Each entry has `id`, `name`, `kind`, `senders`, `verified`.

  Verified (seen on the owner's phone):

  | id | senders |
  |---|---|
  | `hdfc` | `HDFCBK`, `HDFCBN` |
  | `canara` | `CANBNK` |
  | `slice` | `SLCBNK`, `SLCEIT` |
  | `sbi` | `SBIUPI`, `SBIINB`, `ATMSBI` |
  | `mobikwik` | `MOBIKW` |
  | `paytm_pb` | `PAYTMB` |

  `verified: false`:

  | id | senders |
  |---|---|
  | `icici` | `ICICIB`, `ICICIT` |
  | `axis` | `AXISBK` |
  | `kotak` | `KOTAKB` |
  | `pnb` | `PNBSMS` |
  | `bob` | `BOBTXN`, `BOBSMS` |
  | `union` | `UNIONB` |
  | `indian` | `INDBNK` |
  | `boi` | `BOIIND` |
  | `central` | `CENTBK` |
  | `idfc` | `IDFCFB` |
  | `yes` | `YESBNK` |
  | `indusind` | `INDUSB` |
  | `au` | `AUBANK` |
  | `federal` | `FEDBNK` |
  | `idbi` | `IDBIBK` |
  | `sbicard` | `SBICRD` |
  | `amex` | `AMEXIN` |
  | `onecard` | `ONECRD` |
  | `airtel_pb` | `AIRBNK` |
  | `jio_pb` | `JIOPBS` |

  Templates keep using `senders`, now the resolved codes.

`Parser.senderCode` keeps returning the regex group. A new private step maps it through `resolveBankCode`. `_matchTemplates` receives the resolved code.

The Kotlin `IngestGate` needs no code change: it already compiles the bundle's `classifier.bankSender`. Check that Java accepts the lookahead.

- [ ] **Step 4: Run the tests and see them pass**

Run: `dart test` (engine) and `cd mobile/android && ./gradlew :app:testDebugUnitTest --tests '*IngestGateTest*'`
Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK)

```bash
git add mobile/packages/fincy_engine mobile/assets/parser mobile/android
git commit -m "feat(engine): accept hyphenless bank senders; bundle bank list (v2)"
```

---

### Task 2: Template kinds, safety checks, "not completed" messages

**Files:**
- Create: `lib/src/parse/safety.dart`
- Modify: `lib/src/parse/bundle.dart` (`BankTemplate`), `lib/src/parse/outcome.dart:3-11`, `lib/src/parse/parser.dart:24-86`, `mobile/assets/parser/bundle.json` (`classifier.notCompleted`)
- Test: `test/parser_test.dart`, `test/fixtures/sms.json`

**Interfaces:**
- Produces:
  - `enum TemplateKind { payment, cardPayment }`. The default is `payment`. `cardPayment` is a payment received on a credit card (Task 8 treats it as a transfer).
  - `BankTemplate.kind`, `BankTemplate.companion` (bool, default false), `BankTemplate.verified` (bool, default true).
  - `NonFinancialKind.notCompleted`.
  - `bool passesSafety(BankTemplate t, Paise amount, String text)` in `safety.dart`.
  - `Paise? balanceIn(String text)`.
  - `Direction? verbDirection(String text)`.
  - `ParserStamp` unchanged. `Parsed` gains `final TemplateKind kind; final bool companion;`, which default to `payment`/`false` in its const constructor.

- [ ] **Step 1: Write the failing tests**

Each line below is a fixture in `sms.json` with its expected outcome. Bodies are synthetic.

- "UPI txn of Rs.137.00 thru A/C XX1111 on 29-1-26 at 19:35:12 to RAVI KUMAR failed due to …-Canara Bank", sender `VMCANBNK`: `nonFinancial`, `notCompleted`.
- "TXN DECLINED: Rs.249.00 on 06-07-26 at 12:00 on HDFC Bank Debit Card xx1111. Reason: …", sender `AD-HDFCBK`: `nonFinancial`, `notCompleted`.
- "For the upcoming mandate set for 19/06/2025 ,your account will be debited with Rs.130.00 towards Google Play …-Canara Bank": `nonFinancial`, `notCompleted`.
- "UPI-Mandate successfully created towards Crunchyroll for Rs569.00 -SBI", sender `AD-SBIUPI`: `nonFinancial`, `notCompleted`.

Tests in `parser_test.dart`:

```dart
test('a template amount equal to the balance fails the safety check', () {
  // Synthetic template whose amount group wrongly catches the balance.
  expect(passesSafety(debitTemplate, Paise(270313), 'An amount of INR 2,703.13 has been DEBITED … Total Avail.bal INR 2,703.13'), isFalse);
});
test('a debit template on a credit-verb message fails the safety check', () { … isFalse });
test('an amount of ₹1 crore or more fails the safety check', () { … Paise(1000000000) … isFalse });
test('a normal debit passes', () { … isTrue });
```

- [ ] **Step 2: Run the tests and see them fail**

Run: `dart test test/parser_test.dart`
Expected: FAIL. `notCompleted` and `passesSafety` are undefined.

- [ ] **Step 3: Implement**

Add `classifier.notCompleted` with these patterns:

- `\bdeclined\b`
- `\bfailed\b`
- `will be debited`
- `upcoming mandate`
- `mandate (?:successfully )?created`
- `has requested money`
- `has been set ?up successfully`

`Parser.parse` checks `notCompleted` right after OTP and before the verb check.

In `safety.dart`:

- `balanceIn` reads `(?:avl|avail|available|total avail)\.?\s*bal(?:ance)?\.?\s*(?:is\s*)?(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d+)?)`.
- `verbDirection` returns:
  - `debit` for `debited|spent|sent|paid|withdrawn`,
  - `credit` for `credited|received|deposited|refund`,
  - `null` when both or neither appear.
- A template passes when the verb direction is null or equals its own direction, with the template kind `cardPayment` counting as credit.

`_extract` calls `passesSafety` after the amount parse. On failure it returns `Unknown(UnknownReason.noTemplate)` for now; Task 4 routes it to the fallback.

- [ ] **Step 4: Run the tests and see them pass**

Run: `dart test`
Expected: PASS, with 100% coverage (`dart run coverage:test_with_coverage && dart run tool/check_coverage.dart`).

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): template kinds and #88 safety checks; not-completed messages`

---

### Task 3: Templates from the owner's banks and published formats

**Files:**
- Modify: `mobile/assets/parser/bundle.json` (`templates`)
- Test: `test/fixtures/sms.json`, `test/parser_test.dart` (the existing fixture loop covers new entries)

**Interfaces:**
- Consumes: Task 1 bank ids and codes, Task 2 `kind`/`companion`/`verified`.
- Produces: template ids used by later tests: `canara_debited` (companion), `canara_credited` (companion), `canara_upi_paid`, `canara_upi_credit`, `canara_neft_credit`, `slice_upi_sent`, `slice_upi_received`, `slice_card_spent`, `slice_card_txn`, `slice_autopay`, `slice_card_repayment` (`cardPayment`), `hdfc_upi_sent_v2`, `hdfc_upi_mandate_sent`, `hdfc_card_spent_debit`, `hdfc_card_payment` (`cardPayment`), `sbi_upi_credit`, `sbi_transfer_credit`, `mobikwik_wallet_debit`, `mobikwik_wallet_credit`, `paytm_pb_credit`.

- [ ] **Step 1: Write the failing fixtures**

Add one positive fixture per template id above to `sms.json`, using these synthetic shapes. Expected facts are in each entry's `expect`. Account digits must come out as in the "account" column.

| id | synthetic body | account |
|---|---|---|
| canara_debited | `An amount of INR 2,500.00 has been DEBITED to your account XXX111 on 16/11/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report cyber fraud- Canara Bank` | `111` |
| canara_credited | `An amount of INR 10,000.00 has been CREDITED to your account XXX111 on 03/05/2026.Total Avail.bal INR 10,249.41.- Canara Bank` | `111` |
| canara_upi_paid | `Rs.106.00 paid thru A/C XX2111 on 21-2-26 19:06:02 to RAVI KUMAR, UPI Ref 400000000001. If not done, SMS BLOCKUPI to 9000000000.-Canara Bank` | `2111` |
| canara_upi_credit | `Your a/c no. XX2111 has been credited with Rs.157.00 on 2/3/26 3:04 PM from a/c no. XX3833 (UPI Ref no 400000000002)-Canara Bank` | `2111` |
| canara_neft_credit | `An amount of INR 8,709.55 has been credited to XXXXXXX111 on 24/10/2025 towards NEFT by Sender ACME CORP, IFSC TEST0100000, Sender A/c XXXX8144, TEST BANK, Mumbai, UTR TESTN00000000001, Total Avail. Bal INR 17,148.17- Canara Bank` | `111` |
| slice_upi_sent | `Rs. 600 sent from a/c xx9111 on 05-Dec-26 to RAVI KUMAR (UPI Ref: 400000000003). Not you? Call 9000000000 - slice` | `9111` |
| slice_upi_received | `Rs. 600 received in slice A/c xx9111 on 07-Dec-26 from RAVI KUMAR via UPI (Ref ID: 400000000004). Avl. Bal. Rs. 59,899.97 - slice` and `Received Rs. 6,000 on 07-Dec-26 in your A/c xx9111 via UPI (Ref ID. 400000000005). Avl. Bal. Rs. 59,667.68 - slice` (two fixtures, one template or two) | `9111` |
| slice_card_spent | `Rs. 540 spent on your credit card xx8111 at Blinkit on 05-Dec-26 (UPI Ref: 400000000006). Not you? Call 080-0000-0000 - slice` | `8111` |
| slice_card_txn | `Your slice credit card transaction of Rs. 235 on Blinkit is successful. If not you, call 9000000000 - slice` | none |
| slice_autopay | `Successfully paid Rs.64 from slice a/c XX9111 to JioHotstar on 29-Nov-26 via UPI AutoPay. UMN - 0000aaaa@slc - slice` | `9111` |
| slice_card_repayment | `Repayment of Rs.6,177.29 received for the slice credit card. The amount has been credited to your card account - slice` | none |
| hdfc_upi_sent_v2 | `Sent Rs.81.00\nFrom HDFC Bank A/C x6111\nTo RAVI KUMAR\nOn 03/07/25\nRef 400000000007\nNot You?\nCall 18000000000/SMS BLOCK UPI to 9000000000` | `6111` |
| hdfc_upi_mandate_sent | `UPI Mandate:\nSent Rs.59.00\nfrom HDFC Bank A/c 6111\nTo RAVI KUMAR\n27/11/26\nRef 400000000008\nNot You? Call 18000000000/SMS BLOCK UPI to 9000000000` | `6111` |
| hdfc_card_spent_debit | `Spent Rs.4299 From HDFC Bank Card x5111 At ACME STORE 2026-10-28:12:53:18 Bal Rs.1701 Not You? Call 18000000000/SMS BLOCK DC  5111 to 9000000000` | `5111` |
| hdfc_card_payment | `DEAR HDFCBANK CARDMEMBER, PAYMENT OF Rs. 1853.00 RECEIVED TOWARDS YOUR CREDIT CARD ENDING WITH 6908 ON 2-12-2026.YOUR AVAILABLE LIMIT IS RS. 48000.00` and `HDFC Bank Cardmember, Payment of Rs 1853 was credited to your card ending 6908 on 02/DEC/2026.` | `6908` |
| sbi_upi_credit | `Dear SBI UPI User, ur A/cX2111 credited by Rs25 on 18Mar24 by  (Ref no 400000000009)` | `2111` |
| sbi_transfer_credit | `Dear SBI User, your A/c X2111-credited by Rs.604 on 08Feb25 transfer from RAVI KUMAR Ref No 400000000010 -SBI` | `2111` |
| mobikwik_wallet_debit | `Rs.860.0 has been debited from your MobiKwik wallet. Remaining balance: Rs.0.19. Not you? Please report on help@example.com -MobiKwik` | none |
| mobikwik_wallet_credit | `You have received Rs. 799 in your MobiKwik wallet via Pocket UPI from RAVI KUMAR updated wallet balance is Rs. 860.19.` | none |
| paytm_pb_credit | `Rs.180 has been credited back to your account - 2111. UPI Ref no: 400000000011. For support, http://m.paytm.me/care :PPBL` | `2111` |

For each `verified: false` bank from Task 1, add at least one UPI debit and one credit template written from that bank's published SMS format. Give each one a positive fixture and one negative fixture (a promo from the same sender).

- [ ] **Step 2: Run the tests and see them fail**

Run: `dart test test/parser_test.dart`
Expected: FAIL. The new fixtures give `unknown`.

- [ ] **Step 3: Write the templates in `bundle.json`**

Use one regex per shape, with named groups `amount`, `account`, `counterparty`, `upi`, `ref`, plus date groups when the SMS carries a time.

Rules:

- `canara_debited` and `canara_credited` get `companion: true`.
- The `*_card_payment` and `slice_card_repayment` templates get `kind: cardPayment` and `direction: credit`.
- `HDFCBN` is in the HDFC senders, since transaction SMS also come from it.

- [ ] **Step 4: Run the tests and see them pass**

Run: `dart test`, then the coverage check.
Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(parser): Canara, slice, HDFC, SBI, wallets and published-format templates`

---

### Task 4: Generic fallback reader (#85)

**Files:**
- Create: `lib/src/parse/generic.dart`
- Modify: `lib/src/parse/parser.dart`
- Test: `test/generic_test.dart` (create), `test/fixtures/sms.json`

**Interfaces:**
- Produces:
  - `const genericTemplateId = 'generic';` (exported).
  - `TransactionFacts? readGeneric(String text, {required String bank, required DateTime receivedAt})`.
  - The parser returns `Parsed(facts, ParserStamp(bundle.version, 'generic', 1))` when:
    - no template matched and the sender has a known bank or the body has an account mask, or
    - a template failed safety.

- [ ] **Step 1: Write the failing tests**

```dart
test('reads amount, direction, account, payee and ref from an unknown format', () {
  final f = readGeneric('Rs 1,250.50 debited from A/c XX4321 to ACME STORE on 01-12-26. UPI Ref 400000000012. Avl Bal Rs 9,999.00', bank: 'kotak', receivedAt: t)!;
  expect(f.amount, Paise(125050));
  expect(f.direction, Direction.debit);
  expect(f.accountLast4, '4321');
  expect(f.counterparty?.value, 'ACME STORE');
  expect(f.reference, '400000000012');
});
test('the balance is never taken as the amount', () { … 'Avl Bal Rs 9,999.00 … Rs 50 debited' → Paise(5000) });
test('both or no direction verbs give unknown direction', () { … Direction.unknown });
test('no amount gives null', () { … isNull });
```

Fixture: sender `AD-KOTAKB`, a debit body in no template's shape. Outcome `parsed`, with the expected template id `generic` (extend the fixture loop to check `expect.templateId` when present).

- [ ] **Step 2: Run the tests and see them fail.** Run: `dart test test/generic_test.dart`. Expected: FAIL.

- [ ] **Step 3: Implement `readGeneric`**

- **Amount:** the first currency amount whose match does not start inside a `balanceIn` span.
- **Direction:** `verbDirection` (Task 2), else `Direction.unknown`.
- **Account:** `(?:a/c|acct|account|card)(?:\s*no\.?)?\s*(?:ending(?:\s*with)?\s*)?[x*]*(\d{3,6})`.
- **Payee:** the first match of `\bto\s+(.+?)(?=[,(.;]| on | ref| upi|\n|$)`, `\bat\s+(.+?)(?= on |[.(\n])` or `\bfrom\s+(.+?)(?= via | on |[;(\n])`, through `CounterpartyName.tryFrom`.
- **Reference:** `(?:upi\s*ref(?:\s*no)?|ref(?:erence)?(?:\s*(?:no|id))?|utr|rrn)[:.\s]*([A-Za-z0-9]{6,})`.
- **Method:** `upi` when the text has "upi", `card` when it has "card", else `other`.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(parser): generic fallback marked unsure (#85)`

---

### Task 5: Schema v4

**Files:**
- Modify: `lib/src/store/tables.dart`, `lib/src/store/database.dart:16-42`, `lib/src/domain/transaction.dart:6-22`
- Create: drift snapshot `drift_schemas/fincy/drift_schema_v4.json` and `test/drift/fincy/generated/schema_v4.dart` (`dart run drift_dev make-migrations`)
- Test: `test/migration_test.dart`

**Interfaces:**
- Produces:
  - `enum LedgerClass { spend, income, needsReview, transfer }`. `ledgerEffectOf(transfer, _)` is `Paise(0)`.
  - Table `TxnClassification` (`@DataClassName('ClassRow')`, table `txn_classification`):
    - `txnId` int (primary key),
    - `ledgerClass` text,
    - `category` text,
    - `categorySource` text,
    - `merchantId` text nullable,
    - `patternId` text nullable,
    - `transferKind` text nullable,
    - `linkedTxnId` int nullable,
    - `unsure` bool.
  - Table `UserDecisions` (`@DataClassName('DecisionRow')`, table `user_decisions`):
    - `txnId` int and `kind` text (primary key `{txnId, kind}`),
    - `value` text,
    - `decidedAt` datetime.
    - `kind` is one of `category`, `transfer`, `looksRight`.
  - Table `PatternCandidates` (`@DataClassName('PatternRow')`, table `pattern_candidates`):
    - `id` text (primary key),
    - `kind` text,
    - `ruleJson` text nullable,
    - `category` text nullable,
    - `status` text,
    - `evidence` int,
    - `factsJson` text,
    - `dismissedAt` datetime nullable,
    - `dismissedEvidence` int nullable,
    - `updatedAt` datetime.
  - Cursor names `bundleVersionScanned` and `classifiedAt` in `database.dart`.
  - `schemaVersion => 4`. Migration `if (from < 4) { createTable ×3 }`.

- [ ] **Step 1: Write the failing test**

In `migration_test.dart`: `test('upgrades v3 to v4 keeping rows and adding the three tables', …)`, in the style of the existing v2 to v3 test. Also add a `domain_test.dart` case: `ledgerEffectOf(LedgerClass.transfer, Paise(500)) == Paise(0)`.

- [ ] **Step 2: Run the tests and see them fail.** Run: `dart test test/migration_test.dart test/domain_test.dart`. Expected: FAIL.

- [ ] **Step 3: Implement**

Add the tables, the migration and the enum value. Run `dart run build_runner build` and `dart run drift_dev make-migrations`. Every exhaustive `switch` on `LedgerClass` in the engine and the app now fails to compile; give `transfer` the same treatment as excluded-from-totals (like `needsReview`, but not counted as review).

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test` in the engine, `flutter analyze` in `mobile`. Expected: PASS and no issues.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): schema v4 (classification, decisions, pattern candidates)`

---

### Task 6: Companion merge, unread-sender counter, account suffixes

**Files:**
- Modify: `lib/src/pipeline/ingest.dart:23-126`, `lib/src/store/database.dart` (two queries)
- Create: `lib/src/domain/accounts.dart`
- Test: `test/companion_test.dart` (create), `test/history_test.dart`

**Interfaces:**
- Produces:
  - `bool sameAccount(String? a, String? b)`: true when both have at least 3 digits and one ends with the other.
  - `const companionWindow = Duration(minutes: 10);`
  - `FincyDatabase.transactionsNear({required String bank, required int amountPaise, required String direction, required DateTime at, required Duration window})` returns `List<TxnRow>`.
  - `FincyDatabase.countUnreadSender(String code)`: upserts `ingest_stats` kind `unread:<CODE>`.
  - `Future<int> unreadSenderCount()` on `FincyEngine`.
  - `Future<Set<String>> seenBankIds()` on `FincyEngine`, from the distinct `source_events.sender` values resolved through `bankForSender`.

- [ ] **Step 1: Write the failing tests**

```dart
test('a companion SMS after the detailed one adds no transaction', …)       // ledger length 1, counterparty kept
test('a detailed SMS after the companion one fills in the facts', …)       // ledger length 1, counterparty + reference from the detailed one, accountLast4 '2111'
test('companions 11 minutes apart stay two payments', …)
test('two detailed SMS with the same amount never merge on time alone', …)  // no companion flag: two rows
test('backfill newest first merges a pair split across pages', …)          // FakeArchive pageLimit 1
test('a verb-bearing message from an unknown sender counts once per code', …) // unreadSenderCount() == 1 after two messages from AD-ZZBANK
test('seenBankIds lists banks found in the inbox', …)                       // {'hdfc','canara'}
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement**

**`_recordTransaction`.** When the parsed outcome is a companion, or no reference link was found, look for a merge partner:

1. Query `transactionsNear(...)` within `companionWindow`.
2. Keep rows with `sameAccount`.
3. Of those, keep rows where either the new event or the row's existing events (through `txn_events` and the bundle template ids) are companion.
4. On a match, link the event to that row.
5. If the new event is the detailed one, update the row's `counterparty`, `upiId`, `reference`, `accountLast4` (the longer value) and `method` from the new facts.

`parser.parse` returning `NonFinancial(notBankSender)` for a body that matches `transactionVerb` calls `countUnreadSender(code)`. Pass the resolved raw code, never the body.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): merge companion SMS; count unreadable bank senders`

---

### Task 7: Merchant directory and categories

**Files:**
- Create: `mobile/assets/parser/merchants.json`, `lib/src/classify/merchants.dart`
- Modify: `lib/src/engine.dart` (`open` gains `required String merchantsJson`; update every call site: `mobile/lib/app/bootstrap.dart` or wherever `FincyEngine.open` is called, `pubspec.yaml` assets, test support `openMemoryEngine`), `test/architecture_test.dart` (`_pureDirs` gains `classify`, `patterns`)
- Test: `test/merchants_test.dart` (create)

**Interfaces:**
- Produces:
  - `final class Merchant { final String id; final String name; final String category; final String? transfer /* 'cardBill' */; }`
  - `final class MerchantDirectory { factory MerchantDirectory.fromJson(String json); Merchant? match({String? counterparty, String? upiId}); }`
  - `String cleanPayee(String raw)`.
  - `String? keywordCategory(String cleaned)`.
  - The category keys used everywhere: `food`, `groceries`, `transport`, `fuel`, `shopping`, `rent`, `utilities`, `subscriptions`, `entertainment`, `travel`, `personal_transfer`, `health`, `investments`, `other`.

- [ ] **Step 1: Write the failing tests**

```dart
test('gateway prefixes and company suffixes are cleaned', () {
  expect(cleanPayee('RAZ*SWIGGY'), 'SWIGGY');
  expect(cleanPayee('PYU*SWIGGY FOOD'), 'SWIGGY');
  expect(cleanPayee('RSP*SWIGGY PVT LTD FOO'), 'SWIGGY');
  expect(cleanPayee('ZEPTO MARKETPLACE PRIVATE LI'), 'ZEPTO');
});
test('known brands match by name or UPI handle', () {
  expect(dir.match(counterparty: 'SWIGGY LIMITED')?.id, 'swiggy');
  expect(dir.match(counterparty: 'SWIGGY INSTAMART PRIVATE LIMIT')?.id, 'instamart'); // longest alias wins
  expect(dir.match(upiId: 'zomato.order@ybl')?.category, 'food');
  expect(dir.match(counterparty: 'GROWW INVEST TE')?.category, 'investments');
  expect(dir.match(counterparty: 'CRED CLUB')?.transfer, 'cardBill');
  expect(dir.match(counterparty: 'RAVI KUMAR'), isNull);
});
test('keywords categorise unknown shops', () {
  expect(keywordCategory('MOINUR VEGETABLE SUPPLIER'), 'groceries');
  expect(keywordCategory('MAGGI HOTSPOT CAFE'), 'food');
  expect(keywordCategory('SHIV MEDICAL STORE'), 'health');
  expect(keywordCategory('RAVI KUMAR'), isNull);
});
test('the merchant list is well formed', () {
  // every entry: id unique, category in the key list, aliases non-empty,
  // no alias shared by two entries, each alias matches its own entry
});
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement**

Write `merchants.json` with about 250 entries covering the spec §6.7 groups. Card-bill entries are CRED, `SLICE SMALL FINANCE BANK`, `HDFC CREDIT CARD`, `CREDIT CARD PAYMENT`, `BILLDESK*CC`, `ONECARD`, `SBI CARD` (`transfer: cardBill`, category `other`).

`cleanPayee` steps, in order:

1. Upper-case the name.
2. Strip `^[A-Z]{2,8}\*`.
3. Strip trailing tokens in `{LTD, LIMITED, LIMIT, LI, PVT, PRIVATE, INDIA, MARKETPLACE, FOOD, FOO, FOOD2, TECHNOLOGIES, SERVICES}`.
4. Strip digits and punctuation, then collapse spaces.

`match` steps:

1. Check UPI handle hints first (the part of the UPI id before `@` contains the hint).
2. Then check the cleaned name, preferring the longest alias that prefixes it.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): bundled Indian merchant directory and keywords`

---

### Task 8: Transfer rules (#86)

**Files:**
- Create: `lib/src/classify/transfers.dart`
- Test: `test/transfers_test.dart` (create)

**Interfaces:**
- Consumes: `sameAccount` (Task 6), `MerchantDirectory` (Task 7), `TemplateKind` (Task 2).
- Produces:
  - `enum TransferKind { pair, ownName, cardBill, user }` (exported).
  - `final class TransferTxn { final int id; final Paise amount; final Direction direction; final DateTime at; final String bank; final String? account; final String? counterparty; final String? upiId; final String? reference; final TemplateKind kind; final bool merchant; }`
  - `final class TransferMark { final TransferKind kind; final int? linkedId; }`
  - `Map<int, TransferMark> findTransfers(List<TransferTxn> txns, {String? userName, required MerchantDirectory merchants})`
  - `bool nameMatches(String userName, String payee)`
  - `const transferPairWindow = Duration(minutes: 30);`

- [ ] **Step 1: Write the failing tests**

```dart
test('a debit and a credit of the same amount in two own accounts within 30 min pair up', …) // both ids marked pair, linked to each other
test('a shared UPI reference pairs even beyond 30 min', …)
test('the same account never pairs with itself', …)
test('a debit to a known merchant never pairs', …)
test('closest in time wins, one to one', …) // two credits, one debit
test('own name: titles, spacing and truncation match', () {
  expect(nameMatches('Asha Verma', 'MR ASHA  VERMA'), isTrue);
  expect(nameMatches('Asha Verma', 'ASHA VE'), isTrue);
  expect(nameMatches('Asha Verma', 'ASHA SHARMA'), isFalse);
});
test('a one-word or short name never matches', () {
  expect(nameMatches('Raj', 'RAJESH GENERAL STORE'), isFalse);
  expect(nameMatches('Al Bo', 'AL BO TRADERS'), isFalse); // tokens under 3 letters
});
test('card payments and card-bill payees are transfers; card purchases are not', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement `findTransfers`**

Pair matching is a greedy assignment sorted by time gap. `nameMatches` works like this:

- Normalise both names: upper case, drop `MR`, `MRS`, `MS`, `SHRI`, `SMT`, `DR`, collapse spaces.
- Keep the user's tokens of 3+ letters. Return false when fewer than 2 remain.
- The first and last of those tokens must each be a prefix of consecutive payee tokens, in order.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): self-transfer and card-bill detection (#86)`

---

### Task 9: Pattern detectors (#87)

**Files:**
- Create: `lib/src/patterns/patterns.dart`
- Test: `test/patterns_test.dart` (create)

**Interfaces:**
- Produces (exported):
  - `enum PatternKind { rides, regularPayee, recurring, foodDelivery, quickCommerce, dayParts }`
  - `enum PatternStatus { suggested, confirmed, dismissed, off, insight }`
  - `enum PayeeScope { newPayees, onePayee }`
  - `final class PatternRule { final Set<int> weekdays; final int startHour; final int endHour; final int minPaise; final int maxPaise; final PayeeScope scope; final String? payeeKey; Map<String, Object?> toJson(); factory PatternRule.fromJson(Map<String, Object?>); }`
  - `final class PatternTxn { final int id; final int paise; final DateTime atIst; final String? payeeKey; final bool p2p; final String? merchantId; final String? merchantCategory; }`
  - `final class PatternCandidate { final String id; final PatternKind kind; final PatternRule? rule; final String? category; final PatternStatus status; final int evidence; final Map<String, int> facts; }`. The facts keys are `count`, `minPaise`, `maxPaise`, `medianPaise`, `startHour`, `endHour`, `perWeekX10`, `peakHour`.
  - `final class PatternPolicy { const PatternPolicy({int minCount = 8, int minWeeks = 3, int windowHours = 3, int newPayeeMaxSeen = 2, int regularMinCount = 8, int foodMaxPaise = 20000, int rentMinPaise = 300000}); }`
  - `List<PatternCandidate> detectPatterns(List<PatternTxn> txns, {required DateTime nowUtc, PatternPolicy policy = const PatternPolicy()})`
  - `bool matchesRule(PatternRule rule, PatternTxn t, Map<String, int> payeeCounts)`
  - `String patternId(PatternKind kind, PatternRule? rule)` = `'${kind.name}:${weekdays sorted joined by ''}:$startHour:${minPaise ~/ 5000}-${maxPaise ~/ 5000}:${payeeKey ?? ''}'`

- [ ] **Step 1: Write the failing tests** (synthetic users, so detectors are proven generic)

```dart
test('weekday morning payments to new people become a rides candidate', …)
  // user A: 12 weekdays over 4 weeks, 08:10-09:40 IST, ₹80-₹160, 12 different payees
  // → one candidate kind rides, category 'transport', rule weekdays {1..5}, startHour 8, endHour 11, minPaise/maxPaise = p10/p90
test('a different user with evening rides gets an evening window', …) // user B: 18:00-20:30, ₹200-₹350
test('fewer than 8 payments or under 3 weeks gives nothing', …)
test('repeated payees are not rides', …)            // same 2 payees → no rides
test('a regular lunch payee suggests food', …)     // one payee, 20 times, 13:00, ~₹40
test('a regular evening payee asks for a category', …) // category null, status suggested
test('rent-like monthly payments suggest rent', …) // reuse of recurring rules: ≥3 months, ±10%, ≥₹3,000
test('food delivery and quick commerce give insight-only facts', …) // status insight, facts perWeekX10, peakHour
test('pattern ids stay the same when thresholds change slightly', …)
test('matchesRule respects weekday, hour, band and new-payee scope', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement `detectPatterns`**

Rides algorithm:

1. Take P2P debits only.
2. For each weekday-only window start from 6 to 20, count the payments in `[start, start+3)` whose payee was seen at most `newPayeeMaxSeen` times.
3. Keep windows with at least `minCount` payments and at least `minWeeks` distinct ISO weeks.
4. Pick the best window before 12:00 and the best from 12:00 on.
5. The band is the 10th to 90th percentile of the kept payments.

Use `detectRecurring`'s grouping rules, re-implemented over `PatternTxn` (the pure module cannot import store).

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): generic behaviour pattern detectors (#87)`

---

### Task 10: Classifier, the single writer, and the ledger read

**Files:**
- Create: `lib/src/classify/classifier.dart`, `lib/src/pipeline/classify_all.dart`
- Modify: `lib/src/engine.dart` (`LedgerEntry`, `MonthSummary`, `watchLedger`, `monthSummary`, new methods), `lib/src/budgets/budgets.dart:75-111`, `lib/src/recurring/recurring.dart`, `lib/src/pipeline/history.dart` (call `classifyAll` before the final `done` of each run), `lib/src/pipeline/ingest.dart` (the `ingest` API path calls it too), `lib/fincy_engine.dart`
- Test: `test/classifier_test.dart` (create), `test/engine_test.dart`, `test/history_benchmark_test.dart`

**Interfaces:**
- Consumes: Tasks 5-9.
- Produces:
  - `enum CategorySource { userTxn, userRule, transfer, merchant, pattern, keyword, none }` (exported).
  - `LedgerEntry` gains:
    - `final CategorySource categorySource;`
    - `final String? merchantName;`
    - `final String? patternId;`
    - `final TransferKind? transfer;`
    - `final bool unsure;`
    - `final bool looksRightConfirmed;`

    `ledgerClass` is now the effective class.
  - `MonthSummary` gains `final int unsure;` (the count of spend and income rows that are unsure this month).
  - `FincyEngine` methods:
    - `Future<void> setUserName(String? name)`
    - `Future<void> setTransfer(int txnId, {required bool isTransfer})`
    - `Future<void> setCategory(int txnId, String category)`
    - `Future<void> confirmLooksRight(int txnId)`
    - `Future<void> reclassify()`
  - `Future<void> classifyAll(FincyDatabase db, {required MerchantDirectory merchants, required Map<String, BankTemplate> templates, String? userName, required DateTime nowUtc})` (internal; the only writer of `txn_classification` and `pattern_candidates`).
  - `ClassResult classify(...)` in `classifier.dart` (pure), with this precedence:
    1. `userTxn` (`user_decisions` category),
    2. `userRule` (`CategoryRule`),
    3. transfer (a user `transfer` decision first, then `findTransfers`),
    4. merchant,
    5. confirmed pattern (P2P only),
    6. keyword,
    7. none (`other`).

- [ ] **Step 1: Write the failing tests**

```dart
test('a self-transfer pair is out of spend and income', …)         // monthSummary spend/income exclude both rows; ledger shows transfer: pair
test('undo keeps a pair in spend after a later import and reclassify', …) // setTransfer(id, isTransfer: false) survives catchUp
test('mark as self-transfer works on any payment', …)
test('a card bill payment does not double count card purchases', …)
test('Swiggy is food with merchant name and source merchant', …)
test('a user per-payment category beats the merchant and a confirmed pattern', …)
test('a user payee rule beats the merchant directory', …)
test('a generic-fallback row is unsure until looks-right', …)      // MonthSummary.unsure 1 → 0
test('budgets count effective spend only', …)                       // transfer rows excluded (was direction == debit)
test('recurring ignores transfers', …)
test('own-name rule is off without a user name and on after setUserName', …)
test('classifyAll over 10,000 transactions finishes within 2 s', …) // in history_benchmark_test.dart
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement**

`classifyAll` loads all transactions with their events' template ids, the decisions, the rules and the confirmed pattern rows. It runs `findTransfers` once, then `classify` per row. It writes `txn_classification` in one transaction (delete and insert).

It also runs `detectPatterns` and upserts `pattern_candidates`, keeping `confirmed`, `dismissed` and `off` statuses:

- A dismissed row returns to `suggested` only after 60 days, or when `evidence >= 2 * dismissedEvidence`.
- An insight-only kind is always `insight`.

`watchLedger` reads from the `transactions`, `txn_classification`, `user_decisions` and `category_rules` tables. A row without a classification falls back to the ingest class and the rule resolver. `budgetUsage` and `detectRecurring` use the effective class `spend`.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Then from `mobile`: `flutter test`; app compile errors from the new `LedgerEntry` fields with defaults must not occur, so keep defaults in the constructor. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): classification overlay with transfers, merchants, patterns and user decisions`

---

### Task 11: Pattern API and the rescan after a bundle update

**Files:**
- Modify: `lib/src/engine.dart`, `lib/src/pipeline/history.dart`, `lib/src/pipeline/ingest.dart`, `lib/fincy_engine.dart`
- Test: `test/history_test.dart`, `test/engine_test.dart`

**Interfaces:**
- Produces on `FincyEngine`:
  - `Stream<List<PatternCandidate>> watchPatterns()`: suggested, confirmed, off and insight rows; never dismissed ones.
  - `Future<void> confirmPattern(String id, {String? category})`: `category` is required when the candidate has none.
  - `Future<void> dismissPattern(String id)`
  - `Future<void> turnOffPattern(String id)`
  - `Future<bool> needsRescan()`: true when `bundleVersionScanned < bundle.version` and the backfill was done before.
  - `Stream<ImportProgress> rescan(SmsArchive archive, {int pageLimit = 200})`
  - `ingestOne(..., {bool rescan = false})`

- [ ] **Step 1: Write the failing tests**

```dart
test('confirming a rides pattern categorises matching payments as transport', …)
test('a confirmed pattern never overrides a per-payment fix', …)
test('a dismissed pattern stays hidden until its evidence doubles', …)
test('rescan adds messages the old bundle missed and keeps existing ids', …)
  // open with bundle v1 fixture (copy of the old bundle in test/fixtures/bundle_v1.json), backfill,
  // reopen with v2, needsRescan() true, rescan, new rows added, old txn ids unchanged, needsRescan() false
test('rescan turns an unknown skeleton into a parsed payment', …)
test('rescan does not count non-financial messages again', …)
test('rescan keeps user decisions', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement**

The rescan is a `pageBefore` walk from `null` that touches none of the backfill cursors. With `rescan: true`, `ingestOne` does three things:

1. It skips `countNonFinancial`.
2. When the duplicate match is a `source_events` row with outcome `unknown` or `rejected` and the new outcome is `Parsed`, it updates that row (stamp and facts, outcome `parsed`) and records the transaction.
3. At the end it sets `bundleVersionScanned` and runs `classifyAll`.

`backfill` and `catchUp` on a fresh install set `bundleVersionScanned` to the current version when they finish.

- [ ] **Step 4: Run the tests and see them pass.** Run: `dart test`, then coverage. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(engine): pattern lifecycle and one-time rescan after a bundle update`

---

### Task 12: App wiring: engine assets, user name, rescan, categories

**Files:**
- Modify: wherever `FincyEngine.open` is called in `mobile/lib/app/`, `mobile/pubspec.yaml` (asset `assets/parser/merchants.json`), `mobile/lib/app/import_controller.dart`, `mobile/lib/app/categories.dart`, `mobile/lib/l10n/app_en.arb`
- Create: `mobile/lib/app/engine_user_name.dart`
- Test: `mobile/test/app/import_controller_test.dart`, `mobile/test/app/categories_test.dart` (create or extend), `mobile/test/support/shell_harness.dart` (`openMemoryEngine` passes merchants)

**Interfaces:**
- Consumes: Task 10 `setUserName`, Task 11 `needsRescan`/`rescan`.
- Produces:
  - `final engineUserNameProvider = Provider<void>(...)`: listens to `userNameProvider` and calls `engine.setUserName`. It is watched once in `ImportLifecycle.build`.
  - `ImportRescanning` status: `final class ImportRescanning extends ImportStatus { final ImportProgress progress; }`.
  - Categories `health` (`Icons.local_hospital_outlined`) and `investments` (`Icons.trending_up_rounded`).
  - Strings `categoryHealth`, `categoryInvestments`, `importRescanTitle` ("Reading your past SMS again"), `importRescanBody` ("Fincy learned new bank formats.").

- [ ] **Step 1: Write the failing tests**

```dart
test('after a finished import, a bundle update runs one rescan and shows it', …) // statuses: ImportRescanning … then ImportDone with added counts
test('no rescan when the bundle did not change', …)
test('the user name reaches the engine and updates on change', …)
test('health and investments have labels and icons', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Run: `cd mobile && flutter test test/app`. Expected: FAIL.

- [ ] **Step 3: Implement**

At the end of a run, the controller calls `engine.needsRescan()`. If true, it follows `engine.rescan(bridge)`:

- It emits `ImportRescanning(_plus(_base, p))`.
- It ends in `ImportDone`.
- It keeps the quiet rule from the 2026-12-07 fix: no flash back to zero.

`ImportPage` shows the rescan title and body for `ImportRescanning`. The Home empty state treats it like running.

- [ ] **Step 4: Run the tests and see them pass.** Run: `flutter test`, then `dart run tool/check_coverage.dart`, then `npm run analyze` from the root. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(app): merchant list, user name and rescan wiring; health and investments`

---

### Task 13: Backend: bank requests and registry categories (independent)

**Files:**
- Create: `backend/src/modules/bank-requests/bank-request.entity.ts`, `backend/src/modules/bank-requests/bank-requests.routes.ts`, `backend/src/db/migrations/Migration20261207000100_bank_requests.ts`, `backend/src/db/migrations/Migration20261207000200_registry_categories.ts`, `backend/test/modules/bank-requests/bank-requests.test.ts`
- Modify: `backend/src/db/migrations/index.ts` (append both after `Migration20261206007000_referral_referee_hash`), `backend/src/db/orm.ts` (schema list), `backend/src/http/v1.ts` (`router.use('/bank-requests', bankRequestsRouter());`), `backend/src/modules/wiring.ts:53-75` (`delete from bank_requests where user_id = ?`), `backend/src/modules/registry/registry.entity.ts:6-19` (add `'health'`, `'investments'`), `docs/SECURITY.md` §9 (one line), `site/privacy.html` (one line)

**Interfaces:**
- Produces:
  - `POST /v1/bank-requests` with body `{ bankName: string }`. It answers `204`, `400 invalid_request`, `401`, or `429 rate_limited`.
  - Table `bank_requests`: `id uuid`, `created_at`, `updated_at`, `user_id uuid fk users on delete cascade`, `bank_name varchar(80)`, `bank_key varchar(80)`, index on `bank_key`.

- [ ] **Step 1: Write the failing tests** (`testApp`, `createUser`, `t.bearer` from `backend/test/support`)

```ts
it('stores a trimmed name and its lower-cased key', …)   // '  Kotak   Mahindra Bank ' → bank_name 'Kotak   Mahindra Bank', bank_key 'kotak mahindra bank'
it('rejects empty, 1-char, 81-char and extra fields', …)  // 400 invalid_request
it('needs sign-in', …)                                    // 401
it('allows 5 a day per user', …)                          // 6th → 429
it('account deletion removes the requests', …)            // cleanupDeletedAccount
it('registry accepts health and investments votes', …)    // extend registry.test.ts
```

- [ ] **Step 2: Run the tests and see them fail.** Run: `cd backend && npx vitest run test/modules/bank-requests`. Expected: FAIL.

- [ ] **Step 3: Implement** in the `registry.routes.ts` style:

- zod body `z.object({ bankName: z.string().trim().min(2).max(80) }).strict()`.
- `router.use(requireAuth)`.
- `rateLimit('bank-request', 5, 86400, (req) => req.userId!)`.

The registry migration drops and re-adds the `registry_votes_category_check` constraint with the 14 keys.

- [ ] **Step 4: Run the tests and see them pass.** Run: `npm test` in `backend`; the drift guard `schema drift guard` must pass. Expected: PASS, 100% coverage.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(backend): bank requests; health and investments categories`

---

### Task 14: Supported-banks screen

**Files:**
- Create: `mobile/lib/features/banks/supported_banks_page.dart`, `mobile/lib/features/banks/bank_request.dart`
- Modify: `mobile/lib/app/auth/auth_state.dart:10-20` (add `banks(Routes.supportedBanksStep)` after `sms`), `mobile/lib/features/onboarding/onboarding_flow.dart:45-54` (`banks => android`), `mobile/lib/app/routes.dart`, `mobile/lib/app/router.dart`, `mobile/lib/features/profile/profile_page.dart` ("Money" group row), `mobile/lib/features/onboarding/import_page.dart` (the "Found on your phone" link when done), `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/supported_banks_test.dart` (create), `mobile/test/features/onboarding_test.dart`

**Interfaces:**
- Consumes:
  - `FincyEngine.supportedBanks`, `seenBankIds()`, `unreadSenderCount()` (Tasks 1 and 6).
  - `ApiClient.post`.
- Produces:
  - `Routes.supportedBanks = '/banks/supported'` and `Routes.supportedBanksStep = '/banks-step'`.
  - `class SupportedBanksPage extends ConsumerStatefulWidget { const SupportedBanksPage({super.key, this.step}); final OnboardingStep? step; }`
  - `final bankRequestProvider = Provider<BankRequestSender>(...)` with `Future<void> send(String name)`.

- [ ] **Step 1: Write the failing widget tests**

```dart
testWidgets('lists banks grouped by kind and filters by search', …)
testWidgets('found-on-your-phone banks show a tick', …)
testWidgets('unreadable senders show the request prompt with the count', …)
testWidgets('request my bank sends the typed name and confirms', …)   // FakeApi records POST /v1/bank-requests {'bankName': 'Kotak Mahindra'}
testWidgets('a failed request says it could not send and keeps nothing', …)
testWidgets('in onboarding Continue advances to the next step', …)
testWidgets('works at 200% text and in light theme', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement** with these widgets:

- `FirstRunScaffold` in the onboarding step.
- `FincyScaffold` and `FincyScreenHeader` in Profile.
- A `TextField` styled by the theme for search (there is no shared search widget; keep it in the page).
- `SectionHeader` per kind and `ListRow` per bank.

The request sheet uses `showFincyBottomSheet`. Copy:

- `banksSupportedTitle`: "Make sure your bank is listed"
- `banksFoundOnPhone`: "Found on your phone"
- `banksUnread`: "We saw messages from {count} senders we can't read yet."
- `banksRequest`: "My bank isn't listed"
- `banksRequestSent`: "Thanks. We'll add {bank} soon."
- `banksRequestFailed`: "Could not send. Try again when you're online."

- [ ] **Step 4: Run the tests and see them pass.** Run: `flutter test`, then coverage, then analyze. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(app): supported banks in onboarding and profile, with bank requests`

---

### Task 15: Transfers and unsure in the UI

**Files:**
- Modify: `mobile/lib/features/home/hero_card.dart`, `mobile/lib/features/home/home_page.dart:251-340`, `mobile/lib/features/transaction/transaction_page.dart`, `mobile/lib/features/transaction/transaction_row.dart`, `mobile/lib/features/transaction/entry_display.dart`, `mobile/lib/features/splits/more_sheet.dart:8-16`, the all-transactions page behind `Routes.transactions` (filter `?unsure=1`), `mobile/lib/features/profile/ledger_insights.dart` (`bankAccounts` groups by `sameAccount`-style suffix and `monthSpend` uses the effective class), `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/home_test.dart`, `mobile/test/features/transaction_test.dart`, `mobile/test/features/profile_test.dart`

**Interfaces:**
- Consumes: `LedgerEntry.transfer`, `.unsure`, `.categorySource`, `.merchantName`, `.patternId`, `MonthSummary.unsure`; the engine methods `setTransfer`, `setCategory`, `confirmLooksRight`.
- Produces:
  - `HeroCard` gains `final String? note; final VoidCallback? onNote;`.
  - `enum MoreAction { changeCategory, split, markTransfer, notTransfer, looksRight }`.

- [ ] **Step 1: Write the failing widget tests**

```dart
testWidgets('the hero shows "2 unsure" and opens the unsure list', …)
testWidgets('a self-transfer row is labelled and not in the hero total', …)
testWidgets('Not a self-transfer moves it back into spend', …)
testWidgets('Mark as self-transfer from the More sheet', …)
testWidgets('an unsure payment offers Looks right and Fix', …)
testWidgets('the detail shows why: merchant, pattern or your rule', …)  // "Swiggy · food delivery", "Matches your weekday morning rides"
testWidgets('changing one payment\'s category affects only that payment', …) // setCategory, not upsertRule, from the detail page's per-payment option
testWidgets('bank accounts merge XXX773 and XX2773', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement**

The category sheet offers two options: "Just this payment" (`setCategory`) and "Always for {payee}" (`upsertRule`, as today).

Copy:

- `txnSelfTransfer`: "Self-transfer"
- `txnCardBill`: "Card bill"
- `txnNotTransfer`: "Not a self-transfer"
- `txnMarkTransfer`: "Mark as self-transfer"
- `txnUnsure`: "Fincy isn't sure it read this right"
- `txnLooksRight`: "Looks right"
- `heroUnsure`: "{count} unsure"
- `txnWhyMerchant`: "{merchant} · {category}"
- `txnWhyPattern`: "Matches your {pattern}"
- `txnWhyRule`: "Your rule"

- [ ] **Step 4: Run the tests and see them pass.** Run: `flutter test`, then coverage, then analyze. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(app): self-transfers, card bills and unsure payments in Home and details`

---

### Task 16: Insights "Your patterns"

**Files:**
- Create: `mobile/lib/features/insights/patterns_section.dart`
- Modify: `mobile/lib/features/insights/insights_page.dart` (a new Entrance after the summary), `mobile/lib/app/providers.dart` (`patternsProvider = StreamProvider<List<PatternCandidate>>`), the inbox under `mobile/lib/features/inbox/` (one item per new `suggested` candidate, using its existing item API), `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/insights_test.dart`, `mobile/test/features/patterns_section_test.dart` (create)

**Interfaces:**
- Consumes: `watchPatterns`, `confirmPattern`, `dismissPattern`, `turnOffPattern` (Task 11).
- Produces: `class PatternsSection extends ConsumerWidget`. `String patternTitle(AppLocalizations l10n, PatternCandidate c)` and `String patternFacts(AppLocalizations l10n, PatternCandidate c)` are top-level, for reuse in the transaction "why" line.

- [ ] **Step 1: Write the failing widget tests**

```dart
testWidgets('a suggested rides pattern shows its facts with Yes and Not this', …)
  // "Weekday morning rides" / "75 payments · usually ₹80-150 · 8-10am"
testWidgets('Yes confirms; the card then says Auto-categorising with Turn off', …)
testWidgets('a pattern without a category asks for one on Yes', …)     // category sheet, then confirmPattern(id, category: 'food')
testWidgets('Not this hides the card', …)
testWidgets('insight-only cards show facts and no buttons', …)          // "Food delivery: 4 orders a week, mostly 7-10pm"
testWidgets('empty, loading and error states', …)
testWidgets('a new suggestion appears once in the inbox', …)
```

- [ ] **Step 2: Run the tests and see them fail.** Expected: FAIL.

- [ ] **Step 3: Implement.** Cards are `FincyCard` and buttons are `FincyButton`. The amounts go through the money formatter. Hours use 12-hour IST.

- [ ] **Step 4: Run the tests and see them pass.** Run: `flutter test`, then coverage, then analyze. Expected: PASS.

- [ ] **Step 5: Commit** (after the owner's OK): `feat(app): Your patterns in Insights`

---

### Task 17: Docs

**Files:**
- Modify: `docs/ARCHITECTURE.md`:
  - §2 (built),
  - §6 (gate, fallback, companion, rescan),
  - §7 (the companion exception, transfer pairing),
  - §8 (levels built: 1, 2, 4 as rules/decisions, 5 as patterns, 7 as keywords),
  - the tables list,
  - §13 item 6 answered.
- Modify: `docs/COMMON_FOOTSHOTS.md` (hyphenless senders; companion SMS; account masks of different length), `docs/REVIEW_CHECKLIST.md` and `docs/TESTING_CHECKLIST.md` (new template: fixture plus negative plus safety; merchant entry; detector with two synthetic users), `docs/GOOGLE_PLAY_COMPLIANCE.md` §2.4 (the bank request sends only typed text), `docs/STATUS.md`.

- [ ] **Step 1:** Update each doc above, short and factual.
- [ ] **Step 2:** Run `npm run analyze && npm run typecheck && npm test` from the root. Expected: all green, coverage 100% for the engine, the app and the backend.
- [ ] **Step 3: Commit** (after the owner's OK): `docs: smart ledger`

---

## Scan to pay (added 2026-12-07, decision #89)

**Spec:** `docs/superpowers/specs/2026-12-07-scan-to-pay-design.md`

Tasks 18-21 run after Task 16 and before Task 17. Task 17 (docs) also covers these tasks.

### Task 18: Engine: UPI QR parsing, MCC table, scan matching

**Files:**
- Create: `lib/src/scan/upi_qr.dart` (pure), `mobile/assets/parser/mcc.json`
- Modify: `lib/src/store/tables.dart`, `lib/src/store/database.dart` (schema v5, table `scan_intents`), `lib/src/classify/classifier.dart`, `lib/src/pipeline/classify_all.dart`, `lib/src/engine.dart`, `lib/fincy_engine.dart`, `test/architecture_test.dart` (`scan` is a pure dir)
- Test: `test/upi_qr_test.dart`, `test/scan_match_test.dart`, `test/migration_test.dart`

**Interfaces:**
- Produces:
  - `final class UpiQr { final String uri; final String payeeAddress; final String? payeeName; final String? mcc; final Paise? amount; }`
  - `UpiQr? parseUpiQr(String raw)`: handles UPI URI and Bharat QR (EMV).
  - `String? categoryForMcc(String mcc)`.
  - `FincyEngine.recordScan(UpiQr qr)` returns `Future<void>`.
  - `CategorySource.scan`.
  - The `scan_intents` table has `id`, `pa`, `pn`, `mc`, `amountPaise`, `scannedAt` and `matchedTxnId`.

**Tests:**
- Parse UPI URIs: encoded, upper-case scheme, missing `pn`, `mc=0000`.
- Parse a Bharat QR with tags 26/52/59.
- Reject non-UPI QRs and an invalid `pa`.
- MCC 5411 maps to groceries, 0000 to null.
- A debit within 30 min whose UPI ID equals `pa` gets the category from `mc`, with source `scan`.
- A name match needs the amount to agree when `am` is known.
- A scan does not override a user decision or a transfer.
- An unmatched scan expires after 2 h. (superseded 2026-12-08: no clock expiry; see spec 'Matching the payment')
- v4 upgrades to v5, keeping rows.

### Task 19: Platform: hand-off, shortcut, tile, launcher alias, iOS App Intent

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart` (`OpenUpiResultMsg openUpiPayment(String uri)` with `opened` / `noUpiApp`), regenerated contract files, `ContractHost.kt`, `AndroidManifest.xml` (activity-alias "Fincy Scan" with `fincy://scan`, the `TileService`, static `shortcuts.xml`, the CAMERA permission), `ios/Runner/*` (an `AppIntent` "Scan to pay" plus `AppShortcutsProvider` opening `fincy://scan`; unbuilt here, see #60)
- Test: Kotlin unit tests for the intent builder (unchanged URI, chooser when there is no default, `noUpiApp`) and for the tile's launch intent; `dart run tool/gen_contract.dart --check`

### Task 20: App: scan screen, entry points, gesture guide

**Files:**
- Create: `lib/features/scan/scan_page.dart`, `lib/features/scan/gesture_guide_page.dart`
- Modify: `pubspec.yaml` (`mobile_scanner`), `lib/app/routes.dart` and `router.dart` (`/scan` deep link `fincy://scan`, which opens without the app lock and without Home), the Home chooser card, the settings section "Scan to pay" (on/off, guide), `app_en.arb`

**Tests (widget):**
- Scanning a UPI QR records the scan and calls `openUpiPayment` with the unchanged URI.
- A non-UPI QR shows "This isn't a UPI QR".
- `noUpiApp` shows the message and "Open UPI app".
- A denied camera permission shows the permission state.
- Torch and gallery buttons are present.
- The guide picks a section per phone make (Samsung, Nothing, Pixel tile-only, other, iPhone).
- Scan is hidden when switched off.
- The deep link opens the scanner without the lock.
- 200% text and light theme.

### Task 21: Compliance and privacy for the camera

**Files:** `docs/GOOGLE_PLAY_COMPLIANCE.md` (CAMERA, Data safety: no images leave the phone), `docs/SECURITY.md` §8, `site/privacy.html` (one paragraph), `docs/REVIEW_CHECKLIST.md`, `docs/TESTING_CHECKLIST.md` (scan items)
