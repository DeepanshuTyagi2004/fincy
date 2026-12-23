# Subcategories Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A payment can have an optional subcategory (Transport · Auto), picked in one extra tap, remembered per payee, shown and filterable.

**Architecture:** A nullable `subcategory` column sits beside the category on the verdict, the payee rule and the user's decision; nothing that sums by category changes. In memory a pick is one string, `transport/auto`, split at the engine's entry points. The app's `categoryLabel`/`categoryIcon` understand a pick, so snacks and pills follow.

**Tech Stack:** Dart, Drift (schema v15), Flutter, Riverpod.

**Spec:** `docs/superpowers/specs/2026-12-23-subcategories-design.md`

## Global Constraints

- Work only in the worktree `.claude/worktrees/subcategories`, branch `feat/subcategories`.
- Read `docs/CODING_RULES.md`; for UI work also `docs/UI_RULES.md`. 100% coverage in the engine and the app, by feature tests. No emulator, no golden tests, no raw style numbers or colours outside `lib/app/theme/`.
- Every user string in `mobile/lib/l10n/app_en.arb` with a description; regenerate with `flutter gen-l10n`. Built-in labels are exactly those in the spec's table.
- Never `dart format` generated files (`*.g.dart`, `lib/l10n/gen`, `lib/platform/contract.g.dart`). Restore `contract.g.dart` if it changes.
- Subcategories are for spending only and never leave the phone.
- Totals, budgets and comparisons by category must not change.
- Run only your own test files while working; the controller runs the full suites.
- Commit messages end with the `Co-Authored-By` line the controller gives.

## Review Focus

1. The user picks plain "Just Transport" for a metro payment: it stays plain, not Metro again (Task 1).
2. A today payment sorted as Transport · Auto is changed to Transport · Cab or to plain Transport: the change is written, not taken as a confirmation (Task 3).
3. Undo after changing only the subcategory restores the old one, for a rule and for one payment (Task 1).
4. A deleted subcategory that a list still holds shows as "Transport", never as a raw id (Task 3).
5. The breakdown's subcategory rows add up to the slice, and each opens exactly the rows it sums, including "Not set" (Task 4).

---

### Task 1: Engine: store, classify and edit subcategories

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/categories/subcategories.dart` (catalog, pick helpers, custom subcategory CRUD)
- Modify: `store/tables.dart`, `store/database.dart` (v15), `rules/rules.dart`, `classify/classifier.dart`, `pipeline/classify_all.dart`, `pipeline/classify_new.dart`, `categories/custom_categories.dart` (delete), `engine.dart`, `lib/fincy_engine.dart` (exports); all under `mobile/packages/fincy_engine/lib/src/`
- Generated: `database.g.dart`, `drift_schemas/fincy/drift_schema_v15.json`, `test/drift/fincy/generated/`
- Test: create `mobile/packages/fincy_engine/test/subcategories_test.dart`; extend the existing migration test

**Interfaces (Produces):**

```dart
/// Built-in subcategory keys by spending category, in display order.
const Map<String, List<String>> subcategoryKeys; // exactly the spec's table
/// 'transport' + 'auto' -> 'transport/auto'; a null sub gives the category.
String pickOf(String category, String? subcategory);
/// The inverse; no '/' gives a null subcategory.
({String category, String? subcategory}) splitPick(String pick);

final class CustomSubcategory { final String id; /* custom:<uuid> */ final String category; final String name; }

// FincyEngine
Future<List<CustomSubcategory>> customSubcategories();
Stream<List<CustomSubcategory>> watchCustomSubcategories();
Future<CustomSubcategory> createSubcategory({required String category, required String name, Set<String> reservedNames = const {}});
Future<void> renameSubcategory(String id, {required String name, Set<String> reservedNames = const {}});
Future<void> deleteSubcategory(String id);
// setCategory, upsertRule and addManualExpense accept a pick in `category`.

// LedgerEntry
final String? subcategory;
String get pick => pickOf(category, subcategory);
// CategoryRule
final String? subcategory;
String get pick;
```

Decisions:
- `subcategory` is a nullable text column on `TxnClassification`, `CategoryRules`, `UserDecisions`. `_storeDecision` takes an optional subcategory. `AnswerState` captures whole rows, so Undo needs no new code; test it.
- `CustomSubcategories` table: `id` primary key, `category`, `name`, `createdAt`. Reuse the name check, id maker and `CategoryException` of `custom_categories.dart` (make them shareable, do not copy them). Uniqueness is within the parent. An income parent or an unknown custom parent throws `CategoryProblem.unknown`.
- `ClassInput` gets `userSubcategory` and `ruleSubcategory`; `ClassResult` gets `subcategory`. The verdict's subcategory comes only from the level that chose the category: user, rule, or merchant (Task 2 adds `Merchant.subcategory`; leave it out here). Every other level gives null. Cash-part rows copy it.
- `RuleResolver` gains a lookup that returns the whole rule; keep `ruleCategoryOf`. An entry with no verdict yet takes the rule's subcategory.
- Validation: a pick with an empty part throws `ArgumentError`, and a pick on an income category throws in `setCategory`. A key that is not in the catalog or the table is stored as given.
- `deleteSubcategory` nulls it on decisions and rules in one transaction, removes the row, then `reclassify()`. `deleteCustomCategory` also deletes the category's subcategories and nulls them where the category moves.
- `wipe()` clears the new table (check how it clears the others). The learned-word samples and the registry keep reading the main category only.
- Migration `if (from < 15 && to >= 15)`: three `addColumn` and one `createTable`; follow the notes on v4 for tables created earlier in the same upgrade, so a jump from v2 does not add a column twice.

- [ ] **Step 1: Write failing tests** in `subcategories_test.dart`, through `FincyEngine` as `custom_categories_test.dart` does:
  - `a pick puts the payment in the category with its subcategory`: `setCategory(id, 'transport/auto')` → `category == 'transport'`, `subcategory == 'auto'`, `pick == 'transport/auto'`
  - `always remembers the subcategory for the payee`: `upsertRule(p, 'transport/auto')` → every payment of the payee, and one ingested afterwards (fast tier), has `auto`
  - `the payment's own plain category wins over the payee's subcategory`: rule `transport/auto`, then `setCategory(id, 'transport')` → `subcategory == null`
  - `undo restores the earlier subcategory`, once for one payment and once for a rule, through `captureAnswer`/`restoreAnswer`
  - `a hand-added expense keeps its subcategory`
  - `totals and budgets count the main category`: `budgetUsage` for `transport` includes a `transport/auto` payment
  - `own subcategories`: create, trimmed name, duplicate in the same parent refused, the same name under another parent allowed, rename, delete leaves the payment and the rule in plain `transport`
  - `deleting a category deletes its subcategories`: payments move to the target with no subcategory
  - `a pick with an empty part or on income is refused`
  - `every catalog key is unique in its category`
- [ ] **Step 2: Run** `cd mobile/packages/fincy_engine && dart test test/subcategories_test.dart`. Expected: compile failure on the missing API.
- [ ] **Step 3: Implement.** Then `dart run build_runner build --delete-conflicting-outputs` and `dart run drift_dev make-migrations` (see `docs/COMMON_FOOTSHOTS.md` on `database.steps.dart`: it is not kept). Extend the migration test to v15 with data in `category_rules` and `user_decisions` that survives.
- [ ] **Step 4: Run** the new file, the migration test, `custom_categories_test.dart`, `engine_test.dart` and `dart analyze`. Expected: all pass, no issues.
- [ ] **Step 5: Commit** `feat(engine): subcategories beside the category`.

### Task 2: Engine: merchants that are sure of their subcategory

**Needs:** `feat/more-categories` merged into this branch (controller does it), Task 1.

**Files:**
- Modify: `classify/merchants.dart`, `classify/classifier.dart`, `mobile/assets/parser/merchants.json`
- Test: `merchants_test.dart`, `subcategories_test.dart`

**Interfaces:** Consumes `subcategoryKeys`. Produces `Merchant.subcategory` (`String?`, JSON key `subcategory`).

- [ ] **Step 1: Failing tests:** a `dmrc` payment is `transport/metro`; an `uber` payment has no subcategory; "Just Transport" on a `dmrc` payment stays plain; loading a merchant whose subcategory is not in `subcategoryKeys[category]` is refused the same way as an unknown category; every key of `subcategoryKeys` is in `categoryKeys`.
- [ ] **Step 2: Run them; expect failure.**
- [ ] **Step 3: Implement**, and add `"subcategory"` in `merchants.json` only where the brand sells one thing. Clear groups: metro operators → `metro`; city and state bus operators → `bus`; `nhai_fastag`, `park_plus` → `parking_toll`; `uber_auto` → `auto`; `uber_moto` → `bike_taxi`; self-drive rentals → `rental`; `swiggy`, `zomato`, `eatsure`, `faasos` → `delivery`; coffee and tea chains → `cafe`; quick-commerce brands → `quick_delivery`; electricity boards → `electricity`; water boards → `water`; piped gas and LPG → `gas`; airlines → `flights`; hotel chains → `hotels`; bus operators under travel → `bus`; `irctc_train_ticket`, `confirmtkt`, `trainman`, `ixigo_trains`, `railyatri` → `train`; cinema chains → `movies`; pharmacies → `medicine`; labs → `tests`; hospitals → `hospital`; mutual fund houses → `mutual_funds`; life insurers → `life`; health insurers → `health`; video services → `video`; music services → `music`; jewellers → `jewellery`; EV charging → `ev_charging`. Leave out any brand that sells more than one of them (Uber, Ola, Rapido, Amazon, MakeMyTrip, Apollo, IRCTC, Groww, general insurers, YouTube, petrol pumps). Edit by script that keeps the file's formatting, so the diff is only added lines.
- [ ] **Step 4: Run** both files and the app's asset tests that load `merchants.json`. Expected: pass.
- [ ] **Step 5: Commit** `feat(engine): fill the subcategory of single-purpose merchants`.

### Task 3: App: labels, pickers and managing subcategories

**Needs:** Task 1 and the merge.

**Files:**
- Create: `mobile/lib/app/subcategories.dart` (labels, lookup of own ones), `mobile/lib/features/categories/subcategory_chips.dart`, `mobile/lib/features/categories/subcategory_editor.dart`
- Modify: `lib/app/categories.dart`, `lib/app/providers.dart` (or where `customCategoriesProvider` lives), `features/categories/category_picker.dart`, `category_search.dart`, `features/transaction/category_sheet.dart`, `features/transaction/transaction_page.dart`, `features/sorting/full_category_back.dart`, `features/today/answer_today.dart`, `features/add/add_expense_page.dart`, `features/profile/categories_section.dart`, `features/profile/data_pages.dart`, `features/insights/pattern_rows.dart`, `lib/l10n/app_en.arb`
- Test: create `mobile/test/features/subcategories_test.dart`; extend `test/app/categories_test.dart`

**Interfaces:**
- Consumes: Task 1's API.
- Produces: `String subcategoryLabel(AppLocalizations l10n, String category, String subcategory)`; `List<String> subcategoriesOf(String category)` (built-in, then own); `CustomSubcategories` static lookup and `customSubcategoriesProvider`, kept in step exactly as `CustomCategories`/`customCategoriesProvider` are; `categoryLabel`, `categoryIcon`, `categoryColor`, `categoryColorIn` accept a pick. `categoryLabel(l10n, 'transport/auto') == 'Transport · Auto'`; an unknown subcategory gives `'Transport'`.

Decisions:
- `SubcategoryChips(category, current, onPick, onAdd)`: a `Wrap` of `FilterPill`-style chips at least 48 dp high: `Just {category}`, each subcategory, `+ Add`. Keys: `sub-just-<category>`, `sub-<category>-<key>`, `sub-add-<category>`. The current one is selected and exposed as selected to screen readers.
- `CategoryRows` holds which category is open (one at a time). A row whose `subcategoriesOf` is not empty toggles its chips below it on tap, with an expand icon in place of the radio and an expanded semantics state; the current category starts open. Other rows and `choices` lists (income) pick at once, as today. `CategoryRows` takes `subcategories` (default true); `showCategoryPicker` for patterns passes false, as a pattern stores a main category only. An own category with subcategories in `CustomCategoryPills` opens its chips under the pills.
- `current` in these widgets may be a pick; the row matches by its category part. `showCategorySheet` passes `entry.pick`. A guess is a main category.
- "+ Add" opens the name-only editor sheet; saving picks the new subcategory. Reuse the error texts of the category editor.
- Search matches a subcategory by its own label: such rows show `Transport · Auto` and pick at once. `hasExactCategory` stays about main categories.
- The Home card's four quick chips (`CompactCategoryBack`) still answer in one tap with the main category; "More" gives the chips; its search results include subcategories.
- `answer_today.dart`: compare picks, not categories. `todayAnswerOf` of a sorted payment is `p.entry.pick`, and `yes` uses it, so Yes keeps the subcategory. Check `alerts/` callers of these helpers: a Yes from a notification must not clear a subcategory.
- Add page: when the chosen category has subcategories, its chips show under the category strip; the entry's fallback title stays the main category's name.
- Settings › Categories: tapping any spending category (built-in row; an own category gets a separate button beside edit) opens a sheet with its subcategories: own ones with rename and delete, built-in ones plain, and "Add subcategory". Rules page pills show `rule.pick`.

- [ ] **Step 1: Failing widget tests** in `subcategories_test.dart`, following `custom_category_pickers_test.dart`:
  - tapping Transport opens chips and picks nothing; tapping Auto resolves with `transport/auto`; tapping `Just Transport` resolves with `transport`; tapping Gifts resolves at once
  - the payment page changes a payment to `Transport · Auto`, the snack says so, Undo restores
  - "Always" writes a rule with the subcategory
  - Full view pick with a subcategory flies the card off and stores it
  - a today payment sorted `transport/auto` changed to `transport/cab`, and to plain `transport`, is written; Yes on it keeps `auto`
  - search "auto" finds and picks `Transport · Auto`
  - "+ Add" makes "Office cab", picks it, and it is listed next time; a duplicate name shows the error
  - Settings: add the first subcategory to Gifts, rename, delete; its payment then reads "Gifts"
  - the add page saves `food/cafe`
  - a deleted subcategory's label is the plain category
  - 320 × 568, text scale 2.0 and dark: the open sheet has no overflow
  - every key of `subcategoryKeys` has a label (no raw key shown)
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/subcategories_test.dart`; expect failure.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** it plus the existing category, sorting, today, alerts, add, transaction and pattern tests, and `flutter analyze`. An existing test that taps a category which now has subcategories must tap `Just …` as well; change nothing else in it.
- [ ] **Step 5: Commit** `feat(app): pick, add and manage subcategories`.

### Task 4: App: show, filter and break down by subcategory

**Needs:** Task 3.

**Files:**
- Modify: `features/transaction/entry_display.dart`, `payment_detail_parts.dart`, `features/transactions/transaction_filter.dart`, `transactions_page.dart`, `features/insights/breakdown.dart`, `category_breakdown.dart`, `insights_page.dart`, `lib/app/routes.dart`, `features/profile/ledger_csv.dart`, `settings_extra_pages.dart`, `lib/l10n/app_en.arb`
- Test: extend `transactions_test.dart`, `subcategories_test.dart`, the breakdown and CSV tests

**Interfaces:**
- Consumes: `LedgerEntry.pick`, `subcategoriesOf`, `subcategoryLabel`.
- Produces: `TransactionFilter.subcategory` (`String?`: null any, `''` none set), query parameter `sub`; `Slice.subcategories` (`List<({String? key, Paise amount})>`, largest first, "Not set" (null key) last, empty when no payment of the slice has a subcategory).

Decisions:
- `typeLabel` and `shownCategory` for a spend use the pick, so rows, spoken labels and the payment page pill read "Transport · Auto". "Why" lines keep the main category. A row's label must still ellipsize on a narrow phone.
- Transactions: with a category chosen that has subcategories, a third pill row shows All, each subcategory and Not set. Changing the category clears the subcategory. `isActive`, `narrowsMonth`, `copyWith`, `withoutLinkedPart` and `fromQuery` handle it. A deleted own subcategory's payments count as Not set. Search finds a payment by its subcategory's name.
- Breakdown: under the selected slice's detail, one row per `Slice.subcategories` entry with name and amount; tapping opens Transactions with the slice's own link plus `sub`. The "other" slice has none. The rows sum to the slice.
- CSV: header `Subcategory` after `Category`; built-in ones keep their key, own ones use their name, blank when none.

- [ ] **Step 1: Failing tests:** the row and the detail pill read `Transport · Auto`; filtering Transport then Auto leaves only the auto rows and the month card counts them; Not set shows the rest; switching to Food clears it; search "auto" finds the row; breakdown rows for auto ₹400, cab ₹900 and none ₹120 read in the order Cab, Auto, Not set, sum to ₹1,420, and each opens exactly its rows; no rows when nothing has a subcategory; the CSV column; no overflow at 320 × 568 with text scale 2.0.
- [ ] **Step 2: Run them; expect failure.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** the touched test files, `cross_screen_taps_test.dart`, `chart_taps_test.dart`, `flutter analyze`. Expected: pass.
- [ ] **Step 5: Commit** `feat(app): show, filter and break down by subcategory`.

### Task 5: Docs, full checks, final review (controller)

- [ ] `DECISIONS.md` row 224, `ARCHITECTURE.md` (schema v15, files), `STATUS.md`, `UI_RULES.md` (picker chips), `TESTING_CHECKLIST.md`, `PROJECT_OVERVIEW.md` one line under custom categories (owner agreed).
- [ ] `npm run analyze`, `npm run typecheck`, `npm test` from the root, once, with both coverage gates.
- [ ] Whole-branch review on Opus, including cross-screen consistency; fix; PR. No merge without the owner.
