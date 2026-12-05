# Engine Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Create `mobile/packages/fincy_engine`, a pure-Dart package that turns bank SMS text into a deduplicated ledger of transactions with monthly totals, behind one `FincyEngine` facade, fully tested without any device.

**Architecture:** Follows ARCHITECTURE.md §3 and §6–§9, thinned to a first milestone. An SMS goes `Parser.parse` (classify first, then per-bank JSON templates) → one write unit per event (identity dedupe, text-free event row, reconcile by reference, ledger row). The app is not wired yet; native ingestion (Android, iOS) feeds this engine in later plans.

**Tech Stack:** Dart 3.11, Drift (SQLite) with `NativeDatabase.memory()` in tests, `crypto` (HMAC-SHA256), `meta`, `package:test`, `package:coverage`.

**Spec:** `docs/ARCHITECTURE.md` (§3 layout and rules, §6 ingestion, §7 reconciliation, §9 data model, §10 privacy), `docs/CODING_RULES.md`, `docs/TESTING_CHECKLIST.md` (Parsing, Reconciliation). Read `docs/COMMON_FOOTSHOTS.md` (Money, Deduplication, Privacy) before Task 1.

## Scope

In: package skeleton, coverage gate, architecture test, CI; money/time/privacy types; parser (classifier + 4 bank templates: HDFC, SBI, ICICI, Axis); Drift store; event identity; reconciliation by shared reference; ingest pipeline; facade with ledger stream and month summary.

Out (later plans, each marked with a `ponytail:` comment where the shortcut lives): notifications and the notification/SMS proximity match (§7 probable match, union-find), refunds and reversals, classification and categories (§8), user decisions and `v_ledger`, `Skeleton` rows for rejected events, bundle rev quarantine and re-parse (§6), poison-event dead-lettering, closed-enum `Log`, sync, export/erase, app wiring, native code.

**Plan-level calls (deviations from ARCHITECTURE.md §9, recorded in Task 6):** facts and references live as columns on `source_events` instead of separate `event_facts_rows` / `event_refs` tables; the ledger is read from `transactions` directly until `v_ledger` exists (it needs classifications and decisions first).

## Global Constraints

- Package path `mobile/packages/fincy_engine`, Dart SDK `^3.11.0`. Runtime deps: `drift`, `meta`, `crypto` only. Dev deps: `test`, `lints`, `drift_dev`, `build_runner`, `sqlite3`, `coverage`.
- The engine never imports `package:flutter`, `dart:ui` or `package:dio`. Pure modules (`lib/src/domain`, `privacy`, `parse`, `reconcile`, `ingest`) never import `store/`, `pipeline/` or `package:drift`.
- Money is integer paise (`Paise`). Never `double`.
- All stored and returned `DateTime`s are UTC. Drift reads back local time for `dateTime()` columns: call `.toUtc()` on every read.
- No column stores message text. `RawText` is the only holder of message text and nothing after `Parser.parse` accepts it.
- No `print(` in `lib/`.
- 100% line coverage of hand-written code (`*.g.dart` excluded). Tests are feature-level unit/integration tests; no emulator or device (CODING_RULES.md §4).
- Fixtures are synthetic. Never paste a real SMS.
- Clean, simple code per CODING_RULES.md §1; mark deliberate shortcuts `// ponytail: <limit>; <upgrade path>`.
- Work on branch `feat/engine-foundation`. Run commands from `mobile/packages/fincy_engine` unless stated.

## Review Focus

1. Real SMS bodies use `\r\n` line breaks → parse exactly like `\n` (Task 4 fixture `hdfc_upi_sent_crlf`).
2. Currency written as `₹` or upper-case `RS.` → parses (Task 4 fixtures `hdfc_upi_sent_rupee_sign`, `sbi_upi_debit_upper`).
3. Arbitrary garbage text from a bank sender → `parse` returns an outcome, never throws (Task 4 fuzz test).
4. A message received just after IST midnight on the 1st counts in the new IST month, not the old UTC month (Task 5 month-boundary test).
5. A bank re-sending the same alert from a different operator prefix (`VM-` vs `BX-`) → one transaction, not two (Task 5 prefix test).

---

### Task 1: Package skeleton, money, coverage gate

**Files:**
- Create: `mobile/packages/fincy_engine/pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `lib/fincy_engine.dart`, `lib/src/domain/money.dart`, `tool/check_coverage.dart`, `test/domain_test.dart`, `test/architecture_test.dart`
- Modify: root `package.json` (scripts)

**Interfaces:**
- Produces: `extension type const Paise(int value)` with `static Paise? tryParseRupees(String text)` and `Paise operator +(Paise other)`; script `dart run tool/check_coverage.dart` (exit 1 below 100%).

- [ ] **Step 1: Create the branch and the package.** `git switch -c feat/engine-foundation`. `pubspec.yaml`: name `fincy_engine`, `publish_to: none`, sdk `^3.11.0`; add deps with `dart pub add drift meta crypto dev:test dev:lints dev:drift_dev dev:build_runner dev:sqlite3 dev:coverage`. `analysis_options.yaml`: include `package:lints/recommended.yaml`; `analyzer.language`: `strict-casts`, `strict-inference`, `strict-raw-types` true; exclude `**/*.g.dart`. `.gitignore`: `.dart_tool/`, `coverage/`. Barrel `lib/fincy_engine.dart` exports `src/domain/money.dart show Paise`.

- [ ] **Step 2: Write the failing tests** in `test/domain_test.dart`, group `Paise.tryParseRupees`:

```dart
expect(Paise.tryParseRupees('250.00'), const Paise(25000));
expect(Paise.tryParseRupees('1,00,000.00'), const Paise(10000000)); // Indian grouping
expect(Paise.tryParseRupees('12,345,678.00'), const Paise(1234567800)); // western grouping
expect(Paise.tryParseRupees('1,499'), const Paise(149900));
expect(Paise.tryParseRupees('499'), const Paise(49900));
expect(Paise.tryParseRupees('1234.5'), const Paise(123450));
expect(Paise.tryParseRupees('0.00'), const Paise(0));
for (final bad in ['', '1,2,3.00', '1.234', '12,34', ',100', '1,000.', 'abc', '-5']) {
  expect(Paise.tryParseRupees(bad), isNull, reason: bad);
}
expect(const Paise(100) + const Paise(250), const Paise(350));
```

- [ ] **Step 3: Write `test/architecture_test.dart`.** Walk every `.dart` file under `lib/`. Assert: no file contains `package:flutter`, `dart:ui`, `package:dio` or `print(`; no file under `lib/src/domain`, `privacy`, `parse`, `reconcile`, `ingest` contains `/store/`, `/pipeline/` or `package:drift`. Each failure message names the file.

- [ ] **Step 4: Run, expect FAIL.** `dart test` → `Paise` tests fail (not implemented).

- [ ] **Step 5: Implement `Paise` in `lib/src/domain/money.dart`.** Accept plain digits, Indian grouping (`^\d{1,2}(,\d{2})*,\d{3}`), or western grouping (`^\d{1,3}(,\d{3})+`), then optional `.` with 1–2 digits. Integer arithmetic only.

- [ ] **Step 6: Implement `tool/check_coverage.dart`.** Read `coverage/lcov.info`; for each `SF:` record under `lib/` whose path does not end in `.g.dart`, collect `DA:<line>,<hits>`; print `path:line` for every hit count of 0 and the total `covered/total`; exit 1 if any line is uncovered or the file is missing.

- [ ] **Step 7: Run checks, expect PASS.** `dart analyze --fatal-infos` → no issues. `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart` → all tests pass, `100.0%`.

- [ ] **Step 8: Wire root scripts** in `package.json`: `install:all` also runs `cd mobile/packages/fincy_engine && dart pub get`; `analyze` also runs `dart analyze --fatal-infos` there; `test` also runs `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart` there. Run `npm run analyze` and `npm test` from the root → pass.

- [ ] **Step 9: Commit.** `git add -A mobile/packages/fincy_engine package.json`; `git commit -m "feat(engine): package skeleton, Paise, coverage gate"`.

---

### Task 2: Time, transaction and privacy types

**Files:**
- Create: `lib/src/domain/time.dart`, `lib/src/domain/transaction.dart`, `lib/src/domain/counterparty.dart`, `lib/src/privacy/raw_text.dart`, `lib/src/ingest/incoming_sms.dart`
- Modify: `lib/fincy_engine.dart`, `test/domain_test.dart`

**Interfaces:**
- Produces:
  - `DateTime istToUtc({required int year, required int month, required int day, required int hour, required int minute, required int second})`
  - `({DateTime fromUtc, DateTime toUtc}) istMonthRangeUtc(int year, int month)` — `toUtc` exclusive.
  - `enum Direction { debit, credit, unknown }`, `enum LedgerClass { spend, income, needsReview }`, `LedgerClass ledgerClassOf(Direction d)`, `Paise ledgerEffectOf(LedgerClass c, Paise amount)` (spend → negative, income → positive, needsReview → `Paise(0)`).
  - `enum PaymentMethod { upi, card, other }`
  - `final class CounterpartyName { String get value; @internal static CounterpartyName? tryFrom(String raw); }`
  - `final class UpiId { String get value; static UpiId? tryParse(String raw); }`
  - `final class RawText { RawText(String text); int get length; @internal String reveal(); }` — `toString()` returns `RawText(length: N)`; no `toJson`.
  - `final class IncomingSms { IncomingSms({required String sender, required RawText body, required DateTime receivedAt, int? inboxId}); }` — asserts `receivedAt.isUtc`.
  - `final class TransactionFacts { Paise amount; Direction direction; DateTime occurredAt; String bank; String? accountLast4; CounterpartyName? counterparty; UpiId? upiId; String? reference; PaymentMethod method; }` (all `final`, const-free constructor with named required/optional params).
  - Barrel adds: `Direction`, `LedgerClass`, `PaymentMethod`, `RawText`, `IncomingSms`.

- [ ] **Step 1: Write the failing tests** in `test/domain_test.dart`:

```dart
expect(istToUtc(year: 2026, month: 12, day: 5, hour: 18, minute: 49, second: 7),
    DateTime.utc(2026, 12, 5, 13, 19, 7));
final dec = istMonthRangeUtc(2026, 12);
expect(dec.fromUtc, DateTime.utc(2026, 11, 30, 18, 30));
expect(dec.toUtc, DateTime.utc(2026, 12, 31, 18, 30));
expect(istMonthRangeUtc(2026, 1).fromUtc, DateTime.utc(2025, 12, 31, 18, 30));

expect(ledgerClassOf(Direction.debit), LedgerClass.spend);
expect(ledgerClassOf(Direction.credit), LedgerClass.income);
expect(ledgerClassOf(Direction.unknown), LedgerClass.needsReview);
expect(ledgerEffectOf(LedgerClass.spend, const Paise(500)), const Paise(-500));
expect(ledgerEffectOf(LedgerClass.income, const Paise(500)), const Paise(500));
expect(ledgerEffectOf(LedgerClass.needsReview, const Paise(500)), const Paise(0));

expect(RawText('secret 123').toString(), 'RawText(length: 10)');
expect(RawText('secret 123').reveal(), 'secret 123');

expect(CounterpartyName.tryFrom('  CHAI   POINT ')!.value, 'CHAI POINT');
expect(CounterpartyName.tryFrom(''), isNull);
expect(CounterpartyName.tryFrom('A' * 65), isNull);
expect(CounterpartyName.tryFrom('ACC 1234567890'), isNull); // 5+ consecutive digits

expect(UpiId.tryParse('Rahul.K@OKICICI')!.value, 'rahul.k@okicici');
expect(UpiId.tryParse('no-at-sign'), isNull);
expect(UpiId.tryParse('a@b1'), isNull);

expect(() => IncomingSms(sender: 'AD-HDFCBK', body: RawText('x'),
    receivedAt: DateTime(2026)), throwsA(isA<AssertionError>()));
```

- [ ] **Step 2: Run, expect FAIL.** `dart test test/domain_test.dart`.

- [ ] **Step 3: Implement the types** listed under Interfaces, one file each as listed. `CounterpartyName.tryFrom`: trim, collapse internal whitespace, length 1–64, reject 5+ consecutive digits. `UpiId.tryParse`: lower-case, match `^[a-z0-9._-]{2,256}@[a-z]{2,64}$`.

- [ ] **Step 4: Run checks, expect PASS.** `dart analyze --fatal-infos`; `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart` → 100%.

- [ ] **Step 5: Commit.** `git commit -am "feat(engine): time, transaction and privacy types"` (add new files first).

---

### Task 3: Parser bundle and message classifier

**Files:**
- Create: `mobile/assets/parser/bundle.json`, `lib/src/parse/bundle.dart`, `lib/src/parse/outcome.dart`, `lib/src/parse/parser.dart`, `test/parser_test.dart`, `test/fixtures/sms.json`, `test/support.dart`

**Interfaces:**
- Consumes: `IncomingSms`, `RawText.reveal`, `TransactionFacts`, `Paise`, `istToUtc`, `CounterpartyName.tryFrom`, `UpiId.tryParse` (Task 2).
- Produces:
  - `final class ParserBundle { static ParserBundle fromJson(String json); int get version; }` — throws `FormatException` on a malformed bundle or invalid regex (load time only).
  - `sealed class ParseOutcome`; `final class Parsed(TransactionFacts facts, ParserStamp stamp)`; `final class NonFinancial(NonFinancialKind kind)`; `final class Rejected(RejectReason reason, ParserStamp stamp)`; `final class Unknown(UnknownReason reason)`.
  - `enum NonFinancialKind { notBankSender, otp, loanAd, promo, reminder, balanceOnly, other }`, `enum RejectReason { invalidAmount, invalidDate }`, `enum UnknownReason { noTemplate }`.
  - `final class ParserStamp { int bundleVersion; String templateId; int templateRev; }`
  - `final class Parser { Parser(ParserBundle bundle); ParseOutcome parse(IncomingSms sms); }`
  - `test/support.dart`: `ParserBundle loadBundle()` reads `../../assets/parser/bundle.json` (relative to the package root).

**Bundle format** (`mobile/assets/parser/bundle.json`; all regexes case-insensitive, dot-all):

```json
{
  "version": 1,
  "classifier": {
    "bankSender": "^[A-Z]{2}-([A-Z0-9]{3,9})(?:-[A-Z])?$",
    "otp": ["\\b\\d{4,8}\\b is (?:your|the) (?:otp|one time password)", "\\botp\\b\\s*(?:is|:)\\s*\\d{4,8}"],
    "transactionVerb": "\\b(?:debited|credited|sent|spent|withdrawn|received)\\b",
    "loanAd": ["pre-?approved loan", "loan of (?:rs|inr|₹)"],
    "promo": ["cashback", "\\boffer\\b", "t&c", "apply now"],
    "reminder": ["\\bis due\\b", "\\bdue on\\b"],
    "balanceOnly": ["avl\\.? bal", "available balance"]
  },
  "templates": []
}
```

**Classification order** (`Parser.parse`, Task 3 part): sender does not match `bankSender` → `NonFinancial(notBankSender)`; any `otp` matches → `otp`; no `transactionVerb` → first matching of `loanAd`, `promo`, `reminder`, `balanceOnly` in that order, else `other`. A message with a verb goes to templates (Task 4); until Task 4, it returns `Unknown(noTemplate)`.

- [ ] **Step 1: Write fixtures** `test/fixtures/sms.json`: a list of `{name, sender, body, receivedAt (ISO UTC), inboxId?, expect}` where `expect` is `{"outcome": "nonFinancial", "kind": "<name>"}` (other outcome shapes come in Task 4). Add these (`receivedAt` `2026-12-05T10:00:00Z` unless stated):

| name | sender | body | kind |
|---|---|---|---|
| otp | AD-HDFCBK | `123456 is your OTP for txn of Rs 500.00 at AMAZON on HDFC Bank card XX1234. Valid for 5 mins. Do not share OTP with anyone.` | otp |
| promo | AD-HDFCBK | `Get Rs 500 cashback on your first UPI payment with HDFC Bank! T&C apply.` | promo |
| loan_ad | AD-HDFCBK | `Pre-approved loan of Rs 2,00,000 for you. Apply now: hdfc.bank/x` | loanAd |
| reminder | AD-HDFCBK | `Your HDFC Bank Credit Card bill of Rs 5,000.00 is due on 10-12-26. Pay now to avoid charges.` | reminder |
| balance_only | VM-SBIINB | `Avl Bal in A/c X5678 is Rs 12,345.67 as on 05-12-26. -SBI` | balanceOnly |
| personal_sender | +919876543210 | `Sent you Rs 500 for dinner` | notBankSender |
| other | AD-HDFCBK | `Your HDFC Bank NetBanking password was changed on 05-12-26.` | other |

- [ ] **Step 2: Write the failing test** `test/parser_test.dart`: load the bundle and fixtures; for each fixture, `test(name, ...)` builds `IncomingSms` and asserts the outcome type and fields named in `expect` (for `nonFinancial`: `isA<NonFinancial>()` with `kind`). Also: `expect(() => ParserBundle.fromJson('{"version":1,"classifier":{"bankSender":"("}}'), throwsFormatException)`.

- [ ] **Step 3: Run, expect FAIL.** `dart test test/parser_test.dart`.

- [ ] **Step 4: Implement** `ParserBundle.fromJson`, the outcome types and the classification order above.

- [ ] **Step 5: Run checks, expect PASS** (analyze, coverage 100%).

- [ ] **Step 6: Commit.** `git add` the new files; `git commit -m "feat(engine): parser bundle and non-financial classifier"`.

---

### Task 4: Bank templates

**Files:**
- Modify: `mobile/assets/parser/bundle.json` (`templates`), `lib/src/parse/bundle.dart`, `lib/src/parse/parser.dart`, `test/fixtures/sms.json`, `test/parser_test.dart`

**Interfaces:**
- Consumes/Produces: as Task 3. `Parser.parse` now returns `Parsed`, `Rejected` and `Unknown`.

**Template format:** `{"id", "rev", "bank", "senders": [sender codes, the `bankSender` capture group], "direction": "debit"|"credit", "method": "upi"|"card"|"other", "pattern"}`. `pattern` uses named groups: `amount` (required), optional `account`, `counterparty`, `upi`, `ref`, and `day`, `month`, `year`, `hour`, `minute`, `second` (all six or none). Templates are tried in file order; first match wins.

**Rules:** amount via `Paise.tryParseRupees`, and `null` or `<= 0` → `Rejected(invalidAmount)`. If the date/time groups are present: 2-digit year → `2000 + y`; out-of-range values (month 1–12, day valid for the month, hour 0–23, minute/second 0–59) → `Rejected(invalidDate)`; else `occurredAt = istToUtc(...)`. Without them, `occurredAt = receivedAt`. `account` keeps its last 4 digits. `counterparty` via `CounterpartyName.tryFrom`, `upi` via `UpiId.tryParse` (an invalid value becomes `null`, not a rejection). Normalise `\r\n` to `\n` before matching. Currency prefix in patterns: `(?:rs\.?|inr|₹)\s*`. Capture `amount` loosely (`[\d,]+(?:\.\d+)?`) and date groups as plain digits, so a malformed value becomes `Rejected`, not a missed match. No template matches → `Unknown(noTemplate)`.

- [ ] **Step 1: Add fixtures** (expect shape `{"outcome":"parsed","amountPaise","direction","occurredAt","bank","accountLast4","counterparty","upiId","reference","method"}`, nulls explicit; `{"outcome":"rejected","reason","templateId"}`; `{"outcome":"unknown","reason":"noTemplate"}`):

| name | sender | receivedAt | body | expect |
|---|---|---|---|---|
| hdfc_upi_sent | AD-HDFCBK | 2026-12-05T13:19:30Z | `Sent Rs.250.00\nFrom HDFC Bank A/C *1234\nTo SWIGGY\nOn 05/12/26\nRef 634512345678\nNot You?\nCall 18002586161/SMS BLOCK UPI to 7308080808` | parsed 25000 debit, occurredAt = receivedAt, HDFC, 1234, SWIGGY, upiId null, ref 634512345678, upi |
| hdfc_upi_sent_crlf | AD-HDFCBK | same | same body with `\r\n` | same as above |
| hdfc_upi_sent_rupee_sign | AD-HDFCBK | same | same body with `Sent ₹250.00` | same as above |
| hdfc_upi_credit | AD-HDFCBK | 2026-12-05T11:00:00Z | `Rs.1,00,000.00 credited to HDFC Bank A/c XX1234 on 05-12-26 from VPA rahul.k@okicici (UPI 634599988877)` | parsed 10000000 credit, occurredAt = receivedAt, HDFC, 1234, counterparty null, rahul.k@okicici, 634599988877, upi |
| hdfc_card_spent | AD-HDFCBK | 2026-12-05T03:45:10Z | `Spent Rs.499 On HDFC Bank Card 1234 At NETFLIX On 2026-12-05:09:15:00. Not You? To Block+Reissue Call 18002586161. Never share your OTP with anyone.` | parsed 49900 debit, occurredAt 2026-12-05T03:45:00Z, HDFC, 1234, NETFLIX, null, ref null, card |
| sbi_upi_debit | VM-SBIUPI | 2026-12-05T09:00:00Z | `Dear UPI user A/C X5678 debited by Rs 120.00 on date 05Dec26 trf to CHAI POINT Refno 634511122233. If not u? call 1800111109. -SBI` | parsed 12000 debit, = receivedAt, SBI, 5678, CHAI POINT, null, 634511122233, upi |
| sbi_upi_debit_upper | VM-SBIUPI | same | same body with `RS 120.00` | same as above |
| icici_upi_debit | JD-ICICIT | 2026-12-04T10:00:00Z | `ICICI Bank Acct XX9012 debited for Rs 1,499.00 on 04-Dec-26; AMAZON PAY credited. UPI:634533344455. Call 18002662 for dispute. SMS BLOCK 9012 to 9215676766.` | parsed 149900 debit, = receivedAt, ICICI, 9012, AMAZON PAY, null, 634533344455, upi |
| axis_upi_debit | AX-AXISBK | 2026-12-05T13:20:00Z | `INR 2,000.00 debited\nA/c no. XX3456\n05-12-26, 18:49:07\nUPI/P2M/634577766655/BIGBASKET\nNot you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank` | parsed 200000 debit, occurredAt 2026-12-05T13:19:07Z, AXIS, 3456, BIGBASKET, null, 634577766655, upi |
| hdfc_bad_amount | AD-HDFCBK | 2026-12-05T10:00:00Z | hdfc_upi_sent body with `Sent Rs.1,2,3.00` | rejected invalidAmount, templateId of the HDFC sent template |
| axis_bad_date | AX-AXISBK | 2026-12-05T10:00:00Z | axis_upi_debit body with `05-13-26, 18:49:07` | rejected invalidDate, templateId of the Axis template |
| kotak_no_template | AD-KOTAKB | 2026-12-05T10:00:00Z | `Rs 300.00 debited from your Kotak A/c XX7777 on 05-12-26` | unknown noTemplate |

Note `icici_upi_debit` contains both `debited` and `credited`: direction comes from the template, never from keywords.

- [ ] **Step 2: Extend `test/parser_test.dart`** to assert the `parsed`, `rejected` and `unknown` shapes (`ParserStamp.bundleVersion == 1` for parsed and rejected). Add the fuzz test: 1,000 random strings (`Random(42)`, length 0–400, characters drawn from ASCII 32–126 plus `\n`, `₹`, digits-heavy) sent as `AD-HDFCBK`; `expect(() => parser.parse(sms), returnsNormally)` for each.

- [ ] **Step 3: Run, expect FAIL.** `dart test test/parser_test.dart`.

- [ ] **Step 4: Write the six templates** in `bundle.json` (ids `hdfc_upi_sent`, `hdfc_upi_credit`, `hdfc_card_spent`, `sbi_upi_debit`, `icici_upi_debit`, `axis_upi_debit`; all `rev: 1`; senders `HDFCBK`, `SBIUPI`, `ICICIT`, `AXISBK`) and implement template matching per the rules above.

- [ ] **Step 5: Run checks, expect PASS** (analyze, coverage 100%).

- [ ] **Step 6: Commit.** `git commit -am "feat(engine): HDFC, SBI, ICICI, Axis templates"`.

---

### Task 5: Store, identity, reconciliation and the engine facade

**Files:**
- Create: `lib/src/store/database.dart` (+ generated `database.g.dart`, committed), `lib/src/ingest/event_identity.dart`, `lib/src/reconcile/reconciler.dart`, `lib/src/pipeline/ingest.dart`, `lib/src/engine.dart`, `test/engine_test.dart`
- Modify: `lib/fincy_engine.dart`

**Interfaces:**
- Consumes: `Parser`, `ParserBundle`, outcomes (Tasks 3–4); domain types (Task 2).
- Produces (public, added to the barrel):
  - `final class FincyEngine { static Future<FincyEngine> open({required QueryExecutor executor, required String parserBundleJson, required List<int> fingerprintKey}); Future<IngestReport> ingest(List<IncomingSms> messages); Stream<List<LedgerEntry>> watchLedger(); Future<MonthSummary> monthSummary(int year, int month); Future<void> close(); @visibleForTesting FincyDatabase get database; }` — `fingerprintKey` must be 32 bytes (`ArgumentError` otherwise).
  - `final class IngestReport { int parsed; int duplicates; int nonFinancial; int rejected; int unknown; }`
  - `final class LedgerEntry { int id; Paise amount; Direction direction; LedgerClass ledgerClass; DateTime occurredAt; String bank; String? accountLast4; String? counterparty; String? upiId; PaymentMethod method; }` — `watchLedger` orders by `occurredAt` descending.
  - `final class MonthSummary { Paise spend; Paise income; int needsReview; }` — IST calendar month via `istMonthRangeUtc`; `spend` is a positive total.
- Internal:
  - `String fingerprintOf(List<int> key, String sender, RawText body)` — hex HMAC-SHA256 of `utf8(sender + '\u0000' + body.reveal())`.
  - `sealed class ReconcileDecision`; `final class LinkTo(int txnId)`; `final class CreateNew`. `ReconcileDecision reconcile(TransactionFacts facts, List<TxnCandidate> sameReference)` — `null` reference → `CreateNew`; first candidate with equal amount and direction → `LinkTo`; else `CreateNew`. `final class TxnCandidate { int id; Paise amount; Direction direction; }`

**Schema** (`FincyDatabase(QueryExecutor e)`, `schemaVersion => 1`):
- `source_events`: `id` autoinc; `sender` text; `inbox_id` int nullable; `fingerprint` text (indexed); `received_at` dateTime; `outcome` text (`parsed`/`rejected`/`unknown`); `reason` text nullable; `bundle_version`, `template_id`, `template_rev` nullable; facts columns nullable: `amount_paise` int, `direction` text, `occurred_at` dateTime, `bank`, `account_last4`, `counterparty`, `upi_id`, `reference` (indexed), `method`.
- `transactions`: `id` autoinc; `amount_paise` int; `direction` text; `ledger_class` text; `occurred_at` dateTime (indexed); `bank`; `account_last4`, `counterparty`, `upi_id`, `reference` nullable; `method` text.
- `txn_events`: `txn_id`, `event_id`; primary key both.
- `ingest_stats`: `kind` text primary key (`NonFinancialKind.name`); `count` int.

**Ingest, per message, in one Drift `transaction`:** parse → `NonFinancial`: upsert `ingest_stats` +1, no other row → else duplicate if an event exists with the same non-null `inbox_id`, or the same `fingerprint` with `|received_at` difference| ≤ 120 s (count `duplicates`, write nothing) → insert `source_events` → if `Parsed`: load `transactions` linked via `txn_events` to events with the same `reference`, `reconcile`, then insert a transaction (`ledger_class` from `ledgerClassOf`) or link the event. `// ponytail:` notes at the 120 s window, the reference-only reconcile (no proximity match yet) and the missing dead-letter handling.

- [ ] **Step 1: Write the failing tests** `test/engine_test.dart` (open with `NativeDatabase.memory()`, the real bundle via `loadBundle` JSON, a fixed 32-byte key; build messages from `test/fixtures/sms.json`):
  1. `ingest(all fixtures)` → `IngestReport(parsed: 9, duplicates: 0, nonFinancial: 7, rejected: 2, unknown: 1)`. Note: `hdfc_upi_sent`, `_crlf`, `_rupee_sign` and `sbi_upi_debit`, `_upper` share references, so `watchLedger().first` has **6** entries (refs 634512345678, 634599988877, 634511122233, 634533344455, 634577766655 and the no-ref Netflix charge), newest first.
  2. Non-financial leaves no row: `source_events` has 12 rows; `ingest_stats` sums to 7; `otp` count 1.
  3. Re-ingest the same batch → `duplicates: 12`, `nonFinancial: 7`, ledger still 6.
  4. `hdfc_card_spent` again with `receivedAt` +10 s → duplicate; again with +200 s → new event and a **second** Netflix transaction (no reference to link on).
  5. Prefix: `sbi_upi_debit` body from sender `BX-SBIUPI` at +5 s → duplicate (the fingerprint uses the normalised sender code); at +300 s → a new event linked to the existing SBI transaction, which then has 3 rows in `txn_events`.
  6. `monthSummary(2026, 12)` after test 1 → `spend: Paise(25000 + 49900 + 12000 + 149900 + 200000)`, `income: Paise(10000000)`, `needsReview: 0`.
  7. Month boundary: `hdfc_upi_sent` with ref changed to `634500000001` and `receivedAt 2026-11-30T19:00:00Z` (00:30 IST, 1 Dec) → counted in `monthSummary(2026, 12)`, absent from `monthSummary(2026, 11)`.
  8. `watchLedger()` emits a new list after a later `ingest`.
  9. Rejected events keep their stamp: the `hdfc_bad_amount` row has `template_id` `hdfc_upi_sent` and no facts.
  10. `FincyEngine.open` with a 16-byte key throws `ArgumentError`.

- [ ] **Step 2: Run, expect FAIL.** `dart test test/engine_test.dart`.

- [ ] **Step 3: Implement** the schema, `dart run build_runner build --delete-conflicting-outputs`, then identity, reconciler, pipeline and facade per Interfaces.

- [ ] **Step 4: Run checks, expect PASS.** From the root: `npm run analyze`, `npm test` (engine coverage 100%).

- [ ] **Step 5: Commit.** `git add -A mobile/packages/fincy_engine`; `git commit -m "feat(engine): store, identity, reconciliation, facade"`.

---

### Task 6: CI and docs

**Files:**
- Create: `.github/workflows/ci.yml`
- Modify: `docs/ARCHITECTURE.md` (§2, §9), `docs/STATUS.md`, `docs/COMMON_FOOTSHOTS.md`, `docs/TESTING_CHECKLIST.md` (Before every PR)

- [ ] **Step 1: Write `ci.yml`** triggered on push and pull_request to `main`, three jobs: `engine` (`dart-lang/setup-dart@v1` sdk `3.11.0`; in `mobile/packages/fincy_engine`: `dart pub get`, `dart analyze --fatal-infos`, `dart run coverage:test_with_coverage`, `dart run tool/check_coverage.dart`); `mobile` (`subosito/flutter-action@v2` flutter-version `3.41.1`; in `mobile`: `flutter pub get`, `flutter analyze --fatal-infos`, `flutter test`); `backend` (`actions/setup-node@v4` node `22`; in `backend`: `npm ci`, `npm run typecheck`, `npm test`).

- [ ] **Step 2: Update docs.** ARCHITECTURE.md §2 "Engine package" row: built (parser with 4 banks, store, reference reconciliation, facade; not yet: notifications, classification, decisions, sync). §9: note the two plan-level calls from the Scope section. TESTING_CHECKLIST "Before every PR": engine coverage gate. COMMON_FOOTSHOTS: "Drift `dateTime()` reads back local time: call `.toUtc()`", plus anything hit during Tasks 1–5. STATUS.md: Built, Next up (Android ingestion, iOS ingestion, classification), session log entry.

- [ ] **Step 3: Verify.** `npm run analyze && npm test` from the root → pass. Push the branch and check the workflow turns green; fix and re-push if not.

- [ ] **Step 4: Commit.** `git add .github docs`; `git commit -m "ci: engine, mobile, backend checks; docs for engine foundation"`.
