# Just paid cards Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every uncategorised spend payment reaches the user as a "Just paid" card on Home (and in a Full view page), where one tap or swipe sorts every payment to that payee.

**Architecture:** The engine builds the question list (`watchCategoryQuestions()`): one `CategoryQuestion` per payee with a guess, four likely categories and a "Later" order stored in a new `question_snoozes` table (schema v11). The app shows it with `SwipeDeck` plus a new `FlipCard`; answers reuse `upsertRule` / `setCategory`, and every answer shows the redesigned `showFincySnack` with Undo.

**Tech Stack:** Flutter (Riverpod, GoRouter, flutter_localizations), pure-Dart engine with Drift (SQLite), `flutter_test`, `package:test`.

**Spec:** `docs/superpowers/specs/2026-12-09-just-paid-cards-design.md` (read it with this plan; §5 is the design, §7a the settled answers). Prototype to match: `docs/design/categorize/just-paid-full-view.html`.

## Global Constraints

- Work only in the worktree `/Users/salescode/Desktop/project/Fincy-just-paid` on branch `feat/just-paid-cards`.
- `docs/UI_RULES.md` in full: in `lib/features` and `lib/widgets` no raw numbers except `0`, `1`, `double.infinity`; no `Color(0x`, `Colors.`, `fontSize:`; new values become tokens in `lib/app/theme/` (`test/app/no_raw_style_test.dart` enforces it).
- Every box is a `FincyCard` (`selected: true` for the lit teal style); every user-facing string goes through `lib/l10n/app_en.arb`.
- Money is integer paise, shown with `formatRupees` / `AmountText`; minus is U+2212; dates and times in IST via the existing formatters.
- Every screen works at 320 dp wide, 200% text, light and dark theme, reduced motion (`MediaQuery.disableAnimations`), with 48 × 48 dp touch targets and screen-reader labels.
- Totals and lists follow the settled snapshot: new providers await `untilSettled(ref)`; widgets render them with `whenKept`, never `when`.
- 100% line coverage gate in the app and in the engine.
- Implementers run only their own test files (`flutter test <file>` / `dart test <file>`); the controller runs the full suite (`npm test` and `npm run analyze` from the repo root) once at the end.
- Commit at the end of every task with a Conventional Commit message ending in `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Never push.

## Review Focus

1. **The deck's item list changes under the user** (an answer reclassifies, a read settles, a question vanishes or a new one arrives mid-swipe): no crash, no card answered twice, the top card stays stable. Test in Task 10.
2. **Undo after the stack moved on**: Undo of an "Always" rule brings the payee's card back in its ordered place; Undo of "Just this payment" brings back that one payment. Test in Task 8.
3. **A payment with no payee and no UPI ID**: the switch and "Always" are hidden, the More sheet offers only "Just this payment", and Yes uses `setCategory`. Tests in Tasks 6 and 9.
4. **A guess or likely chip pointing at a custom category that was deleted**: the engine never returns a deleted category key. Test in Task 3.
5. **A payee with hundreds of payments and a ₹99,99,99,999 total, with a long name**: the card shows the count and the amount without overflow at 320 dp and 200% text. Test in Task 9.

---

### Task 1: Guess step and rule-key parity

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/classify/guess.dart`
- Test: `mobile/packages/fincy_engine/test/guess_test.dart`

**Interfaces:**
- Produces: `enum GuessReason { shopWord, person, none }`; `final class CategoryGuess { final String? category; final GuessReason reason; final String? word; }` (`word` is the matched shop word as written in the list, for "Name has '{word}'"); `CategoryGuess guessCategory({String? counterparty, String? upiId})`.

- [ ] **Step 1: Write the failing tests** in `test/guess_test.dart`:
  - `guessCategory(counterparty: 'RAJU KIRANA STORE')` → `category: 'groceries'`, `reason: shopWord`, `word: 'Kirana'`.
  - One case per spec word group (§5.1): `'Gupta Cafe'` → food, `'Shree Chemist'` → health, `'Bharat Petrol'` → fuel, `'Sai Enterprises'` → shopping, `'Style Salon'` → other, `'Anil Auto'` → transport.
  - `'Rahul Kumar'` → `personal_transfer`, `person`; `'Mohit Kumar Sharma'` → `personal_transfer`; `upiId: '9876543210@ybl'` with no name → `personal_transfer`, `person`.
  - `'Q839201@ybl'` as counterparty, `'X'`, `null`/`null`, `'Rahul Kumar Store Delhi'` (4 words with a shop word → shop word wins) → check each.
  - Parity test `rule key matches question key`: for `(upiId: 'Rahul.K@okSBI ', counterparty: 'Rahul  Kumar')`, `normalizeRulePattern(payeeKeyOf(...))` equals the key that `ruleCategoryOf` in `lib/src/rules/rules.dart` looks up first; and a rule on the normalised name matches a row that has only the name.
- [ ] **Step 2: Run** `cd mobile/packages/fincy_engine && dart test test/guess_test.dart`. Expected: FAIL (`guessCategory` undefined).
- [ ] **Step 3: Implement `guessCategory`** in `lib/src/classify/guess.dart`. A const list of `(category, words)` pairs from spec §5.1, matched as whole words, case-insensitive, on the cleaned counterparty (`cleanPayee`). Shop words are checked before the person rule. Person = 2–3 alphabetic words and no shop word, or a UPI local part that is exactly 10 digits. Otherwise `none`.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(engine): guess-only shop words and person shape for category questions`.

### Task 2: Schema v11, snoozes and clearCategory

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/store/tables.dart` (add `QuestionSnoozes` next to `TipDismissals`), `lib/src/store/database.dart` (table list, `schemaVersion => 11`, `if (from < 11 && to >= 11) await m.createTable(questionSnoozes);`), `lib/src/engine.dart` (`wipe()`, new methods)
- Generate: `database.g.dart`, `drift_schemas/fincy/drift_schema_v11.json` (and v10 if missing), `test/drift/fincy/generated/schema_v11.dart`, `database.steps.dart`
- Test: `mobile/packages/fincy_engine/test/migration_test.dart`, `test/category_questions_test.dart` (new; the snooze and clear cases)

**Interfaces:**
- Produces: table `question_snoozes (key TEXT PRIMARY KEY, snoozed_at DATETIME NOT NULL)`; `Future<void> FincyEngine.snoozeQuestion(String key)` (upsert with the engine clock's now); `Future<void> FincyEngine.clearCategory(int txnId)` (deletes the `decisionCategory` row for that txn, then reclassifies like `setCategory`).

- [ ] **Step 1: Write the failing tests:** `upgrades v10 to v11 keeping rows; question snoozes start empty` (same shape as the v9 → v10 test at `migration_test.dart:278`); `snoozeQuestion stores and overwrites the time`; `clearCategory removes only that payment's category and reclassifies to source none`; `wipe clears question_snoozes`.
- [ ] **Step 2: Run** `dart test test/migration_test.dart test/category_questions_test.dart`. Expected: FAIL.
- [ ] **Step 3: Add the table and migration**, then run `dart run build_runner build --delete-conflicting-outputs` and `dart run drift_dev make-migrations`. Update `database.steps.dart` by hand if make-migrations does not (`COMMON_FOOTSHOTS.md` line 89).
- [ ] **Step 4: Implement** `snoozeQuestion` and `clearCategory` in `engine.dart` next to `dismissTip` and `setCategory`. Add `questionSnoozes` to `wipe()`.
- [ ] **Step 5: Run** the tests. Expected: PASS.
- [ ] **Step 6: Commit** `feat(engine): schema v11 question snoozes, clearCategory`.

### Task 3: CategoryQuestion and watchCategoryQuestions

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/classify/category_questions.dart` (pure builder)
- Modify: `lib/src/engine.dart` (stream), `lib/fincy_engine.dart` (exports)
- Test: `test/category_questions_test.dart`

**Interfaces:**
- Consumes: `guessCategory` (Task 1), `question_snoozes` (Task 2).
- Produces (exported): `CategoryQuestion { String key; String? rulePattern; List<int> txnIds; LedgerEntry shown; int count; int totalPaise; String? guess; GuessReason guessReason; String? guessWord; List<String> likely; bool snoozed; }`, `GuessReason`, `Stream<List<CategoryQuestion>> FincyEngine.watchCategoryQuestions()`.

- [ ] **Step 1: Write the failing tests** (seed with the helpers in `test/support.dart`):
  - `only source-none spend rows become questions`: credits, transfers, card bills, needsReview rows, excluded rows, clubbed members and merchant, rule, keyword and pattern rows are absent.
  - `groups by payeeKeyOf`: two UPI-ID rows plus one name-only row give 2 questions; `count`, `totalPaise` and `txnIds` (newest first) are right; `rulePattern` equals the normalised key; a row with no payee gives key `txn:<id>` and a null `rulePattern`.
  - `guess and why`: a 'Kirana' payee has `guess: 'groceries'` and `guessWord: 'Kirana'`.
  - `likely`: 4 unique keys; the guess first; then the user's most-used spend categories over the last 90 days by count (a custom category included); filled with `food`, `groceries`, `shopping`, `other`.
  - `likely never contains a deleted custom category` (Review Focus 4).
  - `order`: band 1 (an uncategorised payment in the last 7 IST days) newest first, then band 2 by `totalPaise` descending (tie: newest), then snoozed, oldest snooze first.
  - `snooze ends on a newer payment`: a question snoozed before a newer uncategorised payment to the same payee is back in its band.
  - `answering removes it`: `upsertRule(q.rulePattern!, 'food')` empties that payee; `setCategory` on `shown` drops `count` by 1 and moves `shown` to the next newest; `removeRule` / `clearCategory` restore it.
- [ ] **Step 2: Run** `dart test test/category_questions_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement `List<CategoryQuestion> buildCategoryQuestions({required List<LedgerEntry> entries, required Map<String, DateTime> snoozes, required Set<String> categoryKeys, required DateTime now})`** in `category_questions.dart`. It is pure; "last 7 days" and "90 days" are measured from `now` in IST, using the same IST helpers as `periodSummary`. `categoryKeys` = the built-in keys plus the live custom category ids.
- [ ] **Step 4: Implement `watchCategoryQuestions()`** in `engine.dart`. It combines `watchLedger()` with a watch on `question_snoozes` and on custom categories, and calls the builder with the engine clock. Export the new types from `lib/fincy_engine.dart`.
- [ ] **Step 5: Run** the tests. Expected: PASS. Then run `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart`. Expected: 100%.
- [ ] **Step 6: Commit** `feat(engine): watchCategoryQuestions, one question per payee with guess and order`.

### Task 4: One Fincy snackbar with an action

**Files:**
- Modify: `mobile/lib/features/shell/fincy_snack.dart`, `mobile/lib/app/theme/home_tokens.dart` (snack tokens: radius, padding, durations 4 s and 6 s)
- Modify (migrate to the helper): `lib/app/app.dart:259`, `lib/features/profile/settings_extra_pages.dart:175,427`, `lib/features/profile/list_pages.dart:419`, `lib/features/profile/profile_frame.dart:464`, `lib/features/profile/email_section.dart:76`, `lib/features/splits/invite_page.dart:86`
- Test: `mobile/test/features/fincy_snack_test.dart`, `mobile/test/app/no_raw_snackbar_test.dart` (new)

**Interfaces:**
- Produces: `void showFincySnack(ScaffoldMessengerState messenger, String message, {String? actionLabel, VoidCallback? onAction, Duration? duration})`.

- [ ] **Step 1: Write the failing tests:**
  - `snack is a lit card with the message`: a `FincyCard` ancestor, `bodyMedium` text, at most 3 lines.
  - `action shows and runs`: the action text in the accent colour, a 48 dp target, `onAction` called once, then the snack closes.
  - `durations`: 4 s without an action, 6 s with one, and `duration` overrides both.
  - The lift above the nav bar stays as today.
  - In `no_raw_snackbar_test.dart`, scan `lib/` and fail on `SnackBar(` or `.showSnackBar(` outside `features/shell/fincy_snack.dart`.
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/fincy_snack_test.dart test/app/no_raw_snackbar_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** The `SnackBar` gets a transparent background and zero elevation, with content = `FincyCard` (padding from tokens) holding a `Row` of the message and an optional `TextButton` in the accent colour. Keep the lift logic. Migrate the 7 call sites, keeping `app.dart`'s 10 s and `email_section`'s token duration through `duration:`.
- [ ] **Step 4: Run** those two tests and the existing tests of the migrated files (`test/features/profile/*`, `test/features/splits/invite*`, and the `app.dart` test). Expected: PASS.
- [ ] **Step 5: Commit** `feat(app): one Fincy snackbar with an optional action (#140)`.

### Task 5: SwipeDeck per-item preview and FlipCard

**Files:**
- Modify: `mobile/lib/widgets/swipe_deck.dart`, `mobile/lib/app/theme/swipe_tokens.dart`
- Create: `mobile/lib/widgets/flip_card.dart`, tokens in `mobile/lib/app/theme/fincy_motion.dart` (`FincyDurations.flipHalf`)
- Test: `mobile/test/widgets/swipe_deck_test.dart`, `mobile/test/widgets/flip_card_test.dart`

**Interfaces:**
- Produces: `SwipeDeck` gains `String Function(T item)? rightLabelOf`, `IconData Function(T item)? rightIconOf`, `SwipeTone rightTone` (`enum SwipeTone { linked, accent }`, default `linked`, so the linked review is unchanged). `FlipCard({required Widget front, required Widget back, required bool showBack, Key? key})`, a 3D Y-axis turn over `2 × FincyDurations.flipHalf`, or a cross-fade when `MediaQuery.disableAnimations` is set.

- [ ] **Step 1: Write the failing tests:** `per-item right label and icon show in the preview`; `accent tone colours the right ring with the accent`; `linked review default unchanged` (existing tests stay green); `canSwipe false keeps the card still` (already supported; pin it for the flipped case); `FlipCard shows back after flip`; `FlipCard cross-fades under reduced motion` (no `Transform` with a rotation in the tree); `back is not hit-testable while front shows`.
- [ ] **Step 2: Run** `flutter test test/widgets/swipe_deck_test.dart test/widgets/flip_card_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** both widgets.
- [ ] **Step 4: Run** the tests, plus `test/features/linked/linked_review_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(widgets): FlipCard, per-item accent preview in SwipeDeck`.

### Task 6: Category sheet search, guess marker and editor name

**Files:**
- Modify: `mobile/lib/features/transaction/category_sheet.dart`, `mobile/lib/features/categories/category_editor.dart`, `mobile/lib/l10n/app_en.arb`
- Create: `mobile/lib/features/categories/category_search.dart`
- Test: `mobile/test/features/category_sheet_search_test.dart` (new), `mobile/test/features/custom_category_pickers_test.dart`

**Interfaces:**
- Produces:
  - `List<String> matchCategories(AppLocalizations l10n, String query, {int? limit})`: built-in and custom keys whose label contains the query, case-insensitive, in `allCategories()` order.
  - `bool hasExactCategory(AppLocalizations l10n, String query)`.
  - `Future<CategoryChoice?> showCategorySheet(BuildContext context, LedgerEntry entry, {String? guess, bool? always})`. `guess` marks that row "Fincy's guess" and pre-selects it when the entry has no category of its own. `always` sets the starting scope.
  - `Future<CustomCategory?> showCategoryEditor(BuildContext context, {CustomCategory? existing, String? initialName})`.

- [ ] **Step 1: Write the failing tests:**
  - The sheet shows "For {payee} · {amount} · {date}" and a search field "Search or create a category". Typing filters the rows.
  - A query with no exact match shows a "Create “gym”" row that opens the editor with `initialName: 'gym'` and returns the new id.
  - `guess` shows "Fincy's guess" on that row.
  - An entry with no payee shows only "Just this payment" (Review Focus 3).
  - `matchCategories` / `hasExactCategory` unit cases, including a custom category.
  - At 320 dp and 200% text there is no overflow.
- [ ] **Step 2: Run** `flutter test test/features/category_sheet_search_test.dart test/features/custom_category_pickers_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** Add the arb keys used here ("Search or create a category", "Create “{name}”", "Fincy's guess", "For {payee} · {amount} · {date}") and run `flutter gen-l10n`. The search field is a `FincyCard` with the search-field radius token from `lib/app/theme/txinbox_tokens.dart` (16, the Transactions search) and `search_rounded`.
- [ ] **Step 4: Run** the tests, plus `test/features/transaction_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(categories): search, create from search and guess marker in the category sheet`.

### Task 7: Shared payment detail widgets

**Files:**
- Create: `mobile/lib/features/transaction/payment_detail_parts.dart`
- Modify: `mobile/lib/features/transaction/transaction_page.dart` (use the shared parts; no visible change)
- Test: `mobile/test/features/payment_detail_parts_test.dart` (new), `mobile/test/features/transaction_test.dart` (must stay green)

**Interfaces:**
- Produces, all public:
  - `PaymentHero({required LedgerEntry entry, bool showPills = true})`: the tile, payee and hero amount; with `showPills: false`, no pills and no why line.
  - `DetailRow({required IconData icon, required String label, required String value})`.
  - `PaymentDetailRows({required LedgerEntry entry, bool compact = false})`: When, the account row and Method, Source. `compact: true` merges Method into the account value as "{bank} ••{last4} · {method}" and uses the short source label.
  - `ViewOriginalSms({required LedgerEntry entry})`.
  - `PayeeMonth({required LedgerEntry entry})`.

- [ ] **Step 1: Write the failing tests:** `compact rows merge method into Paid from`; `compact source label is short`; `hero without pills`; `ViewOriginalSms hidden off Android or with no source`.
- [ ] **Step 2: Run** `flutter test test/features/payment_detail_parts_test.dart`. Expected: FAIL.
- [ ] **Step 3: Move** `_Detail`, `_DetailRow`, `_ViewOriginalSms` and `_PayeeMonth` out of `transaction_page.dart` into the new file, add the `compact` / `showPills` switches, and point `transaction_page.dart` at them.
- [ ] **Step 4: Run** the new test and `test/features/transaction_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `refactor(transaction): shared payment detail parts`.

### Task 8: Questions provider, answering and Undo

**Files:**
- Create: `mobile/lib/features/sorting/sorting_providers.dart`, `mobile/lib/features/sorting/answer_question.dart`
- Modify: `mobile/lib/l10n/app_en.arb` (all remaining strings of spec §5.3)
- Test: `mobile/test/features/sorting/answer_question_test.dart`

**Interfaces:**
- Consumes: `watchCategoryQuestions`, `snoozeQuestion`, `clearCategory` (Tasks 2–3), `showFincySnack` (Task 4).
- Produces:
  - `final categoryQuestionsProvider = StreamProvider<List<CategoryQuestion>>`, which awaits `untilSettled(ref)` and is empty while `firstReadProvider` is true.
  - `Future<void> answerQuestion(WidgetRef ref, ScaffoldMessengerState messenger, CategoryQuestion q, String category, {required bool always})`. "Always" (with a `rulePattern`) runs `upsertRule`; otherwise `setCategory(q.shown.id)`. Then the snack with Undo, which runs `removeRule` / `clearCategory`.
  - `Future<void> snoozeQuestion(WidgetRef ref, CategoryQuestion q)`.
  - `String guessWhy(AppLocalizations l10n, CategoryQuestion q)`: "Name has “{word}”" or "Looks like a person".

- [ ] **Step 1: Write the failing tests** (engine in memory via `shell_harness.openMemoryEngine`):
  - `always writes a rule and the snack says every payment`, with the exact text "{payee} is {Category}. Every {payee} payment from now on.".
  - `just this writes setCategory`, with "This {payee} payment is {Category}.".
  - `no rulePattern forces just this`.
  - `Undo of always restores the question in its ordered place` (Review Focus 2).
  - `Undo of just this restores that payment`.
  - `provider empty during first read`.
  - `snooze moves to the back`.
- [ ] **Step 2: Run** `flutter test test/features/sorting/answer_question_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement**, add all §5.3 strings to `app_en.arb` and run `flutter gen-l10n`.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(sorting): questions provider, answering with Undo`.

### Task 9: Question card (front and both backs)

**Files:**
- Create: `mobile/lib/features/sorting/question_card.dart`, `mobile/lib/features/sorting/compact_category_back.dart`, `mobile/lib/features/sorting/full_category_back.dart`, `mobile/lib/app/theme/sorting_tokens.dart`
- Test: `mobile/test/features/sorting/question_card_test.dart`

**Interfaces:**
- Consumes: Tasks 5–8.
- Produces:
  - `enum QuestionCardSize { home, full }`.
  - `QuestionCard({required CategoryQuestion question, required QuestionCardSize size, required bool flipped, required ValueChanged<bool> onFlip, required void Function(String category, bool always) onAnswer})`. It owns the scope state (default "Always" when `rulePattern != null`).
  - `SortingTokens` holds the pill height (36), touch height (48), full-view pill height (48), guess circle (40), chip height (44) and compact-back gaps.

- [ ] **Step 1: Write the failing tests.**
  - **Home front:**
    - `TxnTile` 54 dp, payee label, "{bank} · {method} · {time}" plus " · {n} payments" when `count > 1`, and the amount.
    - The tag "Fincy's guess · {why}", "{Category}?", and pills Change and ✓ Yes (36 dp visual, 48 dp target, right-aligned).
    - With no guess: "No guess yet", "What was it?", and one pill "Pick a category".
  - **Full front:** `PaymentHero(showPills: false)`, `PaymentDetailRows(compact: true)`, `ViewOriginalSms`, `PayeeMonth`, then the guess block pinned at the bottom with two equal 48 dp pills, centred.
  - **Compact back:**
    - Back button, "What was {payee}?", search, 4 chips (the guess selected), "+ New category" and "··· More" pills, and the switch "Use for every {payee} payment".
    - Typing shows up to 3 matches plus "Create “…”".
    - A chip tap calls `onAnswer` with the switch value.
    - More opens `showCategorySheet(guess:, always:)`, and its result calls `onAnswer`.
    - With no payee, the switch is hidden (Review Focus 3).
  - **Full back:** the inline search, Always / Just this, the full radio list and New category.
  - **Edge cases:** 320 dp at 200% text with a 40-character payee, `count: 999` and a ₹99,99,99,999 total (Review Focus 5); the light theme; the back button calls `onFlip(false)`.
- [ ] **Step 2: Run** `flutter test test/features/sorting/question_card_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** Use `FlipCard` with `showBack: flipped`. Match the prototype for spacing, using only tokens.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(sorting): question card with compact and full backs`.

### Task 10: Just paid section on Home

**Files:**
- Create: `mobile/lib/features/sorting/just_paid_section.dart`
- Modify: `mobile/lib/features/home/home_page.dart` (insert after the actions row at :416, before the calendar; shift the later `Entrance` indices)
- Test: `mobile/test/features/sorting/just_paid_section_test.dart`, `mobile/test/features/home_test.dart`

**Interfaces:**
- Consumes: Tasks 5, 8, 9; `Routes.justPaid` (Task 11, declared there; use the string constant here).
- Produces: `JustPaidSection({EdgeInsets padding = EdgeInsets.zero})`.

- [ ] **Step 1: Write the failing tests:**
  - `hidden when no questions and during first read`.
  - `header shows Just paid, {n} left and Full view`, and Full view navigates to `/just-paid`.
  - `right swipe answers with the guess and current scope`.
  - `right swipe blocked without a guess shows Pick a category first`.
  - `left swipe snoozes`.
  - `swipe disabled while flipped`.
  - `list changes under the deck`: the provider emits a shorter list mid-swipe, then an empty one. There is no exception, the section hides, and no question is answered twice (Review Focus 1).
  - `hint shows only with 2+ left`.
  - In `home_test.dart`, `Just paid sits between the actions and the calendar`.
- [ ] **Step 2: Run** `flutter test test/features/sorting/just_paid_section_test.dart test/features/home_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** `SwipeDeck<CategoryQuestion>` with `itemKey: (q) => q.key`, `rightTone: SwipeTone.accent`, `rightLabelOf` = guess label, `rightIconOf` = `categoryIcon(guess)`, `rightSubLabel` = scope text, `canSwipe` = (not flipped) && (dir is left || guess != null), and `onSwiped` → `answerQuestion` / `snoozeQuestion`.
- [ ] **Step 4: Run** the tests, plus `test/features/home_wiring_test.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(home): Just paid card stack (#137, #138)`.

### Task 11: Full view page

**Files:**
- Create: `mobile/lib/features/sorting/just_paid_page.dart`
- Modify: `mobile/lib/app/routes.dart` (`static const justPaid = '/just-paid';`), `mobile/lib/app/router.dart` (a top-level `GoRoute`)
- Test: `mobile/test/features/sorting/just_paid_page_test.dart`

**Interfaces:**
- Consumes: Tasks 5, 7, 8, 9.
- Produces: `JustPaidPage()`.

- [ ] **Step 1: Write the failing tests:**
  - `top bar has close, progress and {n} left only`.
  - `deck is a snapshot`: a new question emitted while open is not added, and answers do not reshuffle.
  - `progress counts answered of snapshot`, with the screen-reader label "{answered} of {total} sorted".
  - `Later moves the card to the end of the snapshot`.
  - `flip to full back and answer from the list`.
  - `done state shows All caught up and Back to Home pops`, and `Back to Home goes to / when not pushed`.
  - `edge glows and previews on swipe`.
  - 320 dp at 200% text, light theme.
- [ ] **Step 2: Run** `flutter test test/features/sorting/just_paid_page_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** following `linked_review_page.dart`: snapshot in state, `FincyScaffold`, a custom top bar (48 dp `FincyCard` round close, a progress line with the `ReadGlow` colour and glow from tokens, `labelMedium` count), and the hint under the deck.
- [ ] **Step 4: Run** the tests. Expected: PASS.
- [ ] **Step 5: Commit** `feat(sorting): Full view page /just-paid`.

### Task 12: Docs and full suite

**Files:**
- Modify: `docs/UI_RULES.md` (new §4e "Just paid cards and Full view", plus the snackbar rule in §3), `docs/ARCHITECTURE.md` (§2 current state: `watchCategoryQuestions`, `CategoryQuestion`, the guess step, schema v11 `question_snoozes`), `docs/COMMON_FOOTSHOTS.md` (`payeeKeyOf` vs `spendGroupKey`), `docs/REVIEW_CHECKLIST.md` and `docs/TESTING_CHECKLIST.md` ("Category questions" items), `docs/STATUS.md` (Built, In progress, session log)

- [ ] **Step 1: Write the docs** in the existing style, short and factual.
- [ ] **Step 2: Run** from the repo root `npm run analyze` (expected: no issues) and `npm test` (expected: every suite passes, app and engine coverage 100%).
- [ ] **Step 3: Commit** `docs: Just paid cards in UI rules, architecture, checklists and status`.
