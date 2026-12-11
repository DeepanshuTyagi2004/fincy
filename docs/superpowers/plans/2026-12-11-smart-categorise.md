# Smarter auto-categorisation: shop-word library + learning from answers (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Payments to small shops whose names give the category away ("FALOODA SHOP", "KULFI CORNER", "SHARMA GENERAL STORE") get sorted on their own, into Fincy's categories or the user's own. Fincy also learns from the user's answers, and the merchant library grows from 357 to about 1,000 brands.

**Architecture:** Everything runs on the phone, in the pure-Dart engine (`mobile/packages/fincy_engine`).
1. **Shop-word library.** A bundled asset, `mobile/assets/parser/shop_words.json`, loaded like `merchants.json`. It replaces the hard-coded `_keywords` in `classify/merchants.dart` and `_shopWords` in `classify/guess.dart`. Strong words sort a payment (`CategorySource.keyword`). Weak words only suggest (the existing guess).
2. **Custom-category names.** A payee word that equals a word of a user category's name sorts into that category.
3. **Learned words.** At each reclassify, the engine derives word → category from the payments the user sorted. A word that two or more different payees were all put in the same category, and never in another one, sorts new payees with that word (new `CategorySource.learned`). It is derived each time, never stored, so changing an answer changes or removes the learning.

**Tech stack:** Dart (engine), Drift, Flutter (the "why" line only), JSON assets.

**Spec (short design):** owner request on 2026-12-11: "there were many payments where there was hint in names like falooda shop, kulfi shop, general store … device a smart engine that can auto categorise such payments, into relevent category of ours or users. also increase the library of merchants". Owner chose options A + B (an on-phone word library with a strength per word, plus learning from answers). Option C (a cloud or on-phone AI model) was rejected: payee names must not leave the phone (#110, #111). Recorded as decision #163. The thresholds below are Claude's calls (autonomous mode).

## Global Constraints

- On-phone only: no network, no model, no new dependency.
- Coverage: 100% line coverage for the engine (`packages/fincy_engine/tool/check_coverage.dart`) and the app. Strings go in `lib/l10n/app_en.arb`.
- New classify precedence (spend only; credits unchanged), highest first:
  1. userTxn
  2. userRule
  3. transfer
  4. scan
  5. merchant
  6. confirmed pattern
  7. **learned word** (`CategorySource.learned`)
  8. **custom-category name word** (`CategorySource.keyword`)
  9. **strong shop word** (`CategorySource.keyword`)
  10. other / none

  The weak words and the person guess stay guess-only (`guessCategory`), for payments that are still unsorted.
- Matching is on `cleanPayee(name)` output: upper case, letters only, whole words. Each library entry is a whole word or a space-joined phrase of whole words. No substring or fuzzy matching.
- Conflict rule (all three levels): when the name hits more than one category at the same level, the longest matching entry wins (in words, then in letters). An exact tie between different categories means no category at that level, and the next level is tried.
- Learned-word rule:
  - Sources: spend payments whose category the user chose (`userTxn`, or `userRule`).
  - Distinct payees are counted by `payeeKeyOf(upiId:, counterparty:)`.
  - A word qualifies when all of these hold: it has 4 or more letters; it is not in the library's `names` list; it is not in the existing `_stopWords` (move that set to a shared file and do not copy it); it is not a weak word.
  - A qualifying word maps to category C when at least 2 distinct payees with that word were put in C, and no payee with that word was put in another category.
  - Only these payments use learned words: those with no user category and no rule.
- Custom-category name rule: take the words of the custom category's display name, upper-cased, with letters only. A word of 4 or more letters, equal to a payee word, matches. A custom category's name words are not used when they are in `names` or `_stopWords`.
- `shop_words.json` format (version 1):
  ```json
  {"version": 1,
   "strong": {"food": ["KULFI", "FALOODA", "SWEET SHOP"], "...": []},
   "weak":   {"groceries": ["STORE", "PROVISION"], "...": []},
   "names":  ["RAMESH", "KUMAR"]}
  ```
  - The category keys must be engine `categoryKeys`.
  - Each entry is upper case, letters and single spaces only.
  - No entry is listed twice across strong and weak.
  - The loader throws `FormatException` on any violation, like `MerchantDirectory.fromJson`.
- `merchants.json` additions:
  - Follow the existing fields exactly.
  - Add a `upi` handle only for a brand whose handle is well known and certain. Otherwise use `"upi": []`, because a wrong handle sorts payments wrong.
  - Mark generic-word brands `"ambiguous": true`.
  - No alias may be shared between merchants (the loader enforces this).
- Every engine API change is threaded through every caller of `FincyEngine.open`: `lib/main.dart` (app, popup and background entries), `lib/app/bootstrap.dart`, `lib/app/background_main.dart`, `lib/app/app.dart`, and the test harnesses.

## Review Focus

1. A person's name ("RAMESH KUMAR") must never be learned or sorted as a shop: the `names` list and the person guess keep `personal_transfer` as a guess only.
2. "KUMAR MEDICAL STORE" sorts to health. MEDICAL is strong and STORE is weak, and the weak word must not override the strong one.
3. A user who corrects one learned payee into a different category removes that word's learning on the next reclassify, so other payees with the word go back to their next level.
4. A payment the user sorted by hand, or by a rule, is never changed by any new level.
5. A malformed `shop_words.json` fails at engine open with a clear `FormatException`; the bundled file passes the loader in a test.

---

### Task 1: Shop-word library (engine + wiring)

**Files:**
- Create: `packages/fincy_engine/lib/src/classify/shop_words.dart`.
- Modify: `classify/merchants.dart` (remove `_keywords`; `keywordCategory` uses the library), `classify/guess.dart` (`_shopWords` comes from the library's weak words, then its strong words; the `word` in a guess keeps title case), `classify/classifier.dart`, `engine.dart` (`open` takes `required String shopWordsJson`), the app callers listed in Global Constraints, `mobile/pubspec.yaml` (the asset is already under `assets/parser/`; check whether that folder is listed as a whole).
- Create: `mobile/assets/parser/shop_words.json`. Seed it only with today's words, split as the current code does: the `_keywords` words are strong and the `_shopWords`-only words are weak. Task 3 fills it.
- Test: new `packages/fincy_engine/test/shop_words_test.dart`; update `guess_test.dart`, `classifier_test.dart`, `merchants_test.dart` and the engine test harness that opens the engine; add an app test that the bundled asset parses (put it next to the existing merchants asset test, if there is one).

**Interfaces (produces):**
- `final class ShopWords`, with these members:
  - `factory ShopWords.fromJson(String json)`
  - `static final ShopWords empty`
  - `String? strongCategory(String cleaned)`
  - `({String category, String word})? weakOrStrongGuess(String cleaned)`: the guess, with the matched entry in title case
  - `bool isWeak(String word)`
  - `bool isName(String word)`
  - `Set<String> get names`
- `keywordCategory(String cleaned, ShopWords words)` and `guessCategory({String? counterparty, String? upiId, required ShopWords words})`. Thread `ShopWords` from `FincyEngine.open` to every call site.

- [ ] Write failing tests:
  - the loader accepts a valid file and rejects each violation from Global Constraints;
  - strong beats weak (Review Focus 2);
  - a multi-word phrase matches only as whole words;
  - the conflict rule (longest wins; a tie gives null);
  - today's behaviour is kept for every word that is in the current lists;
  - the bundled asset parses.
- [ ] Implement, run `cd mobile/packages/fincy_engine && dart test` plus `dart run tool/check_coverage.dart` (check the tool's header for the exact command), then `cd mobile && flutter analyze` and the app tests touched. Commit.

### Task 2: Learned words + custom-category names

**Files:**
- Create: `packages/fincy_engine/lib/src/classify/learned_words.dart` (pure).
- Create: `packages/fincy_engine/lib/src/classify/name_words.dart` (the shared `_stopWords`, moved out of `category_questions.dart`).
- Modify: `classifier.dart` (add `CategorySource.learned`; `ClassInput` or `classify` gets `Map<String, String> learned` and `Map<String, String> customNameWords`), `engine.dart` (`reclassify`/`classifyIfDirty`: derive `learned` from the current classified rows before classifying; derive `customNameWords` from the `customCategories` table), `category_questions.dart` (import the shared stop words).
- App: `lib/features/transaction/entry_display.dart` `whyCategory`:
  - `CategorySource.keyword` → new ARB `txnWhyName` "Sorted from the shop's name";
  - `CategorySource.learned` → new ARB `txnWhyLearned` "Like other payees you put in {category}".
  Grep the app and the engine for every exhaustive `switch` on `CategorySource` and handle `learned` in each.
- Test: new `learned_words_test.dart`; `classifier_test.dart` (precedence levels 7–9); an engine-level test (setCategory on two FALOODA payees, then a third FALOODA payee is sorted `learned`; correcting one removes it); the `entry_display` test.

**Interfaces:**
- Consumes `ShopWords` (Task 1).
- Produces `Map<String, String> learnWords(Iterable<LearnSample> samples, ShopWords words)`.
  - `final class LearnSample { String payeeKey; String cleanedName; String category; }`: only user-chosen spend rows.
  - `Map<String, String> customNameWords(Iterable<({String id, String name})> customs, ShopWords words)` maps an upper-case word to the custom id.

- [ ] Write failing tests for each rule in "Learned-word rule" and "Custom-category name rule" (Global Constraints), and for Review Focus 1, 3 and 4.
- [ ] Implement, run the engine tests and the coverage check, `flutter analyze`, and the app tests touched. Commit, together with docs: ARCHITECTURE §8 (classify levels, learned words, shop-word library) and `COMMON_FOOTSHOTS` (if a trap was found).

### Task 3: Library content (data only; runs in parallel with Task 1 in its own worktree)

**Files:**
- `mobile/assets/parser/shop_words.json` (the full content, in the Task 1 format).
- `mobile/assets/parser/merchants.json`.

- [ ] `shop_words.json`, about 1,500 entries across the 14 categories, English plus common Hindi and Hinglish shop words in Latin script:
  - Indian shop words, for example food: KULFI, FALOODA, CHAAT, PAAN, MITHAI, HALWAI, SWEETS, BHOJANALAYA, JUICE, LASSI, CHAI; groceries: KIRANA, PANSARI, SABZI, DAIRY, DOODH, ATTA CHAKKI, GENERAL STORE; health: AUSHADHALAYA, DAWAKHANA, PATHOLOGY, DIAGNOSTIC; fuel: PETROL PUMP, CNG; transport: PARKING, TOLL; utilities: RECHARGE, ELECTRICALS.
  - Strong means the word almost always means that category. Generic business words (STORE, TRADERS, ENTERPRISES, AGENCY, CENTRE, POINT, CORNER, SHOP, BHANDAR) are weak, or left out.
  - `names` holds about 400 common Indian first names and surnames.
- [ ] `merchants.json`: grow it to about 1,000 entries with Indian brands people pay by UPI or card. Cover the thinner categories first (fuel, groceries, food chains, health chains, education, insurance, electricity boards and utilities, telecom, travel and bus, cinemas, jewellery, electronics, fashion, gyms). Follow the Global Constraints rules for `merchants.json`.
- [ ] Validate with a short script, or with the engine loaders through `dart test test/merchants_test.dart`:
  - JSON is valid;
  - the categories are valid;
  - no alias is shared between merchants;
  - no shop-word entry is duplicated;
  - no shop word is equal to a merchant alias (a merchant wins anyway, but list it).

  Commit in the worktree, and report the counts per category.
