# Categories for received money (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Received payments get their own categories, which Fincy suggests or sets from the message, and the user can see and change them.
- Categories: Salary, Refund, Interest, Cashback, Investment returns, From friends & family, Other income.
- Today, credits have no category: the detail page shows none, yet it offers "Change category", whose choice is saved but never shown.

**Architecture:**
- **Engine.** A second set of category keys for income. `classify` gets credit levels after the user's own choices:
  1. userTxn;
  2. userRule;
  3. income word: a strong word in the payer name or the message facts (REFUND/REVERSAL → refund; INTEREST / INT.PD / INT CR → interest; CASHBACK → cashback; DIVIDEND, REDEMPTION, MF names → investment returns; SALARY or SAL → salary) sets the category, `CategorySource.keyword`;
  4. the same payer the user already put in an income category → `learned` (reuse the learned-words machinery: income samples learn only income categories);
  5. none.

  Guess only (`guessCategory` for credits):
  - a company-like payer name (PVT LTD, LIMITED, LLP, TECHNOLOGIES, SOLUTIONS, SERVICES, INDIA) → Salary;
  - a person-like name or phone UPI → From friends & family.
- **App.**
  - The detail page shows the category pill and the why-line for income too.
  - The category sheet offers the income categories for a credit and the spend categories for a debit.
  - Insights' income breakdown stays by payer. Optionally add "by category" only if that is a small change. Note it, do not build it.
  - Just paid and Today keep asking only about spend: no new questions.
  - CSV export includes the income category.

**Spec:** owner, 2026-12-11: answered "yes" to "should received payments get their own categories (Salary, Refund, Interest…)". The category list, the words and the levels are Claude's calls in autonomous mode (decision #165).

## Global Constraints

- **Income category keys** (engine), new set `incomeCategoryKeys`: `salary`, `refund`, `interest`, `cashback`, `investment_returns`, `from_people`, `other_income`. Labels (ARB):
  - Salary
  - Refund
  - Interest
  - Cashback
  - Investment returns
  - From friends & family
  - Other income

  Icons come from Material icons, the same way the spend categories pick them.
- The spend categories and their behaviour are unchanged. A credit can never get a spend key from a level, and a debit can never get an income key. `setCategory` and rule writes on a credit accept only income keys; check how the sheet passes them.
- Custom categories stay spend-only (#111 unchanged).
- Transfers (self-transfer, card bill) keep `transferCategory` and get no income category.
- A refund credit keeps any existing linking logic (refund or reversal against a spend). The category is a label only and must not change totals.
- Strings go in ARB. Tokens only. Coverage is 100% for the app and the engine. Both platforms.
- Existing stored rows: credits classified today get `other` with source `none` (`classifier.dart`, which returns `_otherCategory` with `none` for non-spend). After this change their category is `other_income` with source `none`. A reclassify fixes them, and no migration is needed. The app must treat both `other` and `other_income` with source `none` on a credit as "no category".

## Review Focus

1. A salary NEFT credit from "ACME TECH SOLUTIONS PVT LTD" shows the suggested category Salary on the detail sheet, and a single tap sets it. The second month's salary from the same payer is then `learned` Salary.
2. "Refund of Rs 499 … reversed to your account" is Refund, and its totals and linking are unchanged.
3. "Interest credited Rs 12.00" is Interest. A message that only quotes interest rates ("interest rate 7%"), with no credit, is not a payment at all, which is the parser's job; the category level only runs on credits.
4. Changing the category of a credit shows the chosen income category on the detail page. A spend category can never be picked for a credit.
5. Insights income totals are unchanged. Categories never move money between spend and income.

---

### Task 1: Engine — income keys, credit levels, guesses

**Files:**
- `packages/fincy_engine/lib/src/classify/{merchants.dart (categoryKeys / new incomeCategoryKeys), classifier.dart (credit branch), guess.dart (credit guess), learned_words.dart (income samples and income map)}`
- `engine.dart`: `setCategory` and `upsertRule` validation by direction, if keys are validated there
- `mobile/assets/parser/shop_words.json`: add an `"income"` section `{ "salary": [...], "refund": [...], ... }`, or keep the income words in code if that is far simpler. Say which you chose.
- Tests: `classifier_test`, `guess_test`, `learned_engine_test`, a new `income_category_test`.

- [ ] Write tests for Review Focus 1–3 and 5 at engine level, plus "a credit never gets a spend key, a debit never gets an income key". Run them and watch them fail.
- [ ] Implement, run `dart test` and the coverage gate (100%), then commit.

### Task 2: App — show, pick, export

**Files:**
- `mobile/lib/app/categories.dart`: labels, icons, `kIncomeCategories`, and `incomeChoices(guess)` (the sheet picks by the entry's direction; no `categoriesFor` helper was needed).
- `features/transaction/payment_detail_parts.dart`: the pill for income; the `other_income`/`other` with source `none` case shows no pill.
- `entry_display.dart`: the why-line.
- `category_sheet.dart`: lists by direction, with the guess first.
- `profile/ledger_csv.dart`: the income category column.
- ARB and gen-l10n.
- Tests: the widget and unit tests for each.

- [ ] Write tests for Review Focus 4: the sheet for a credit lists only income categories, and picking one shows the pill and the why-line. Add a test that Just paid and Today still never ask about credits.
- [ ] Implement. Run the touched tests, `flutter analyze` and the full app suite once. Commit.
- [ ] Docs: ARCHITECTURE §8 (credit levels), UI_RULES if the category sheet rules mention direction, TESTING_CHECKLIST.
