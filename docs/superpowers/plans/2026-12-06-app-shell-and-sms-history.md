# App Shell and Android SMS History Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the Flutter counter template into the Fincy app: approved design system, four-tab shell with the + chooser, Home and transaction detail live from an encrypted engine database, honest empty states elsewhere, and Android SMS history import with catch-up on open.

**Architecture:** The pure-Dart engine (`mobile/packages/fincy_engine`) gains a gate policy, a `cursors` table (schema v2) and a paged `backfill`/`catchUp` over an `SmsArchive` port. The app (`mobile/lib`) follows `ARCHITECTURE.md` §3: `app/` (bootstrap, router, providers, theme, format), `widgets/`, `features/`, `platform/android_bridge.dart` (the only Pigeon user), `dev/` (debug only). Native Kotlin only gates and pages the SMS inbox through one Pigeon contract.

**Tech Stack:** Flutter 3.41 / Dart 3.11, Riverpod (no codegen), GoRouter, Drift + `sqlite3` with the `sqlite3mc` hook (SQLite3MultipleCiphers), flutter_secure_storage, path_provider, flutter gen-l10n, Pigeon, Kotlin (AGP 8.11.1, Kotlin 2.2.20), JUnit for JVM tests.

**Spec:** `docs/superpowers/specs/2026-12-06-app-shell-and-sms-history-design.md` (including its "Builder answers"). Binding docs: `UI_RULES.md`, `CODING_RULES.md`, `ARCHITECTURE.md` §3–§6 and §10, `GOOGLE_PLAY_COMPLIANCE.md` §2.3–2.4, `SECURITY.md` §8, `COMMON_FOOTSHOTS.md`. Visual reference: `docs/design/fincy-theme/prototype.html`, tokens in `docs/design/fincy-theme/README.md`, motion in `MOTION.md`.

## Global Constraints

- Money is integer paise (`Paise`); never `double`. Display with `₹`, Indian grouping, U+2212 minus for spend, dimmed paise only where the design shows them.
- Times stored UTC; month and week boundaries in IST (engine `istMonthRangeUtc`); the week chart is the current Monday–Sunday IST week, today in teal.
- No raw message text in logs, analytics, errors, `toString`, Pigeon `data class`es or anywhere after `Parser.parse` (`ARCHITECTURE.md` §10). Bodies cross the platform boundary only as `RawText` on the Dart side.
- Features and widgets use tokens only: no `Color(0x…)`, `Colors.*`, `fontSize:` or numeric `EdgeInsets` in `lib/features/` or `lib/widgets/` (`UI_RULES.md` §2, enforced by a test).
- Every screen handles loading, empty, error, content and permission-missing; safe areas only via `FincyScaffold`; text scale 2.0 and 320×568 must not overflow; 48 dp targets; `MediaQuery.disableAnimations` respected (fade ≤ 150 ms or none).
- Strings come from ARB files (`flutter gen-l10n`), English, sentence case, no exclamation marks.
- No fake numbers in release builds; `lib/dev/` is reachable only behind `kDebugMode`.
- The ledger database is encrypted (SQLite3MultipleCiphers, `PRAGMA key` in `setup`), key = 32 random bytes in flutter_secure_storage; `android:allowBackup="false"` plus data-extraction rules excluding the database and secure storage.
- `READ_SMS` is requested only from the disclosure screen's "Allow SMS access" button; declining leaves a usable app. No `RECEIVE_SMS` in this milestone.
- Tests: no emulator, simulator or device (`CODING_RULES.md` §4). No mocks of Fincy's own code; a real in-memory engine; fakes only at the platform boundary (Pigeon host API, secure storage, file system). Engine keeps 100% line coverage; the app gets the same gate in Task 13.
- Checks that must stay green: `npm run analyze`, `npm test`, CI (`.github/workflows/ci.yml`).
- Commit after each task with a conventional message ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`, on branch `feat/app-shell`. Do not push.

## Review Focus

1. A page with only non-financial or personal messages (0 admitted) must still move the cursor, or the import loops forever (Task 3 test `cursor advances past pages with nothing admitted`).
2. Permission revoked mid-import or between opens: import stops cleanly, existing ledger stays, Home shows permission-missing (Task 12 test `revoked permission stops import and keeps data`).
3. Secure storage wiped while the encrypted database exists (reinstall-like): no crash; a fresh database, re-import on Android, and a plain notice (Task 5 test `lost key starts a fresh database`).
4. Overlap between backfill and catch-up, or a reinstall re-importing the same inbox: no duplicate transactions (Task 3 test `overlapping pages do not duplicate`).
5. Home at text scale 2.0 and 320 dp with ₹99,99,99,999.99-size amounts and 60-character payee names: no overflow (Task 8 widget tests).

---

### Task 1: Gate policy in the bundle and in Dart

**Files:**
- Modify: `mobile/assets/parser/bundle.json` (add a top-level `gate` section)
- Create: `mobile/packages/fincy_engine/lib/src/parse/gate_policy.dart`
- Modify: `mobile/packages/fincy_engine/lib/src/parse/bundle.dart`, `lib/src/engine.dart`, `lib/fincy_engine.dart`
- Create: `mobile/assets/parser/gate_fixtures.json` (shared with Kotlin in Task 11)
- Test: `mobile/packages/fincy_engine/test/gate_policy_test.dart`

**Interfaces:**
- Produces: `final class GatePolicy { factory GatePolicy.fromBundle(ParserBundle bundle); bool admits(String sender, RawText body); GatePolicyWire toWire(); }` where `GatePolicyWire = ({String senderPattern, String currencyPattern, List<String> credentialPatterns})` (a record; patterns are case-insensitive). `FincyEngine.gatePolicy` getter. Exported from `fincy_engine.dart`.
- Rules: sender must match `classifier.bankSender`; body must match `gate.currency` = `(?:rs\.?|inr|₹)\s?\d`; body must match none of `classifier.otp`. Bundle `version` stays 1 (templates unchanged).
- `gate_fixtures.json`: array of `{name, sender, body, admit}`; at least: bank UPI debit (admit), bank debit with `Rs.`, `INR`, `₹` (admit), phone-number sender with an amount (reject), bank OTP (reject), bank promo without amount (reject), personal message (reject), lower-case sender (reject). All synthetic.

- [ ] **Step 1: Write failing tests** — `admits every fixture exactly as gate_fixtures.json says` (loop the file, assert `admits(...) == admit`); `toWire carries the bundle's patterns` (sender equals `classifier.bankSender`, credentials equal `classifier.otp`); `engine exposes gatePolicy`.
- [ ] **Step 2: Run** `cd mobile/packages/fincy_engine && dart test test/gate_policy_test.dart` — expect compile failure (no `GatePolicy`).
- [ ] **Step 3: Implement** the class (compile regexes once, `caseSensitive: false`), the bundle `gate` section and parsing, the facade getter and export. `gate_policy.dart` lives in the pure `parse/` directory (no drift imports).
- [ ] **Step 4: Run** the engine suite with coverage: `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart` — all pass, 100%.
- [ ] **Step 5: Commit** `feat(engine): gate policy from the parser bundle`.

---

### Task 2: Cursors table, schema v2 and migration

**Files:**
- Modify: `lib/src/store/tables.dart`, `lib/src/store/database.dart` (+ regenerated `database.g.dart`)
- Create: `mobile/packages/fincy_engine/build.yaml` (drift `databases:` entry for `make-migrations`), `drift_schemas/` (v1 and v2 dumps), generated migration test helpers
- Test: `mobile/packages/fincy_engine/test/migration_test.dart`

**Interfaces:**
- Produces: table `Cursors` (`name` TEXT primary key, `value` INTEGER not null). `FincyDatabase.schemaVersion == 2`; `MigrationStrategy(onUpgrade: from 1 to 2 → createTable(cursors))`. Database methods `Future<int?> cursor(String name)` and `Future<void> setCursor(String name, int value)`.
- Cursor names (constants in `database.dart`): `smsBackfillLow`, `smsCatchupHigh`, `smsBackfillDone` (1 when done).

- [ ] **Step 1: Dump v1 first** from the current schema (`dart run drift_dev make-migrations`, config per drift docs) so the baseline exists, then add the table and bump to v2 and dump v2.
- [ ] **Step 2: Write failing tests** — `upgrades v1 to v2 keeping all rows` (generated verifier: open a v1 database with rows in `source_events` and `transactions`, migrate, assert rows intact and `cursors` exists); `cursor round-trips` (`setCursor('x', 5)`, `cursor('x') == 5`, unknown name → null).
- [ ] **Step 3: Run** `dart test test/migration_test.dart` — fails before the migration exists.
- [ ] **Step 4: Implement** the migration and helpers; regenerate with `dart run build_runner build --delete-conflicting-outputs`; commit generated files (CI checks a clean tree).
- [ ] **Step 5: Run** the full engine suite with the coverage gate — pass. Add `drift_schemas/` and generated test helpers to the coverage `_excluded` list only if they are generated (with a reason).
- [ ] **Step 6: Commit** `feat(engine): cursors table with v1→v2 migration`.

---

### Task 3: SmsArchive port, backfill and catch-up

**Files:**
- Create: `mobile/packages/fincy_engine/lib/src/ports.dart`, `lib/src/pipeline/history.dart`
- Modify: `lib/src/engine.dart`, `lib/fincy_engine.dart`
- Test: `mobile/packages/fincy_engine/test/history_test.dart`, `test/history_benchmark_test.dart` (tagged `benchmark`, still run in CI)

**Interfaces:**
- Consumes: `ingestOne(db, parser, key, sms)` (Task 0, existing; it opens its own `db.transaction`, which nests as a savepoint inside a page transaction), `cursor`/`setCursor` (Task 2).
- Produces (`ports.dart`): `abstract interface class SmsArchive { Future<SmsPage> pageBefore(int? beforeId, int limit); Future<SmsPage> pageAfter(int afterId, int limit); }` and `final class SmsPage { final List<IncomingSms> admitted; final int scanned; final int? lowestId; final int? highestId; }` — `lowestId`/`highestId` cover every scanned row, admitted or not; `scanned == 0` means no more rows. Every admitted `IncomingSms` carries `inboxId`.
- Produces (facade): `Stream<ImportProgress> backfill(SmsArchive archive, {int pageLimit = 200})`, `Stream<ImportProgress> catchUp(SmsArchive archive, {int pageLimit = 200})`, `Future<ImportState> importState()`. `ImportProgress` = cumulative `scanned`, `admitted`, `parsed`, `duplicates`, `rejected`, `unknown`, `nonFinancial`, `bool done`. `ImportState` = `({bool backfillDone, int? lowestId, int? highestId})`. All exported.
- Semantics: backfill pages newest-first from `smsBackfillLow` (null → newest); each page runs in one `db.transaction` that ingests every admitted message and writes the new low cursor (and, on the first page, the high cursor) — so a crash never leaves a cursor past un-ingested messages. `scanned == 0` writes `smsBackfillDone = 1` and emits `done`. catchUp pages oldest-first after `smsCatchupHigh`; if backfill is not done, `catchUp` runs backfill instead. A thrown exception ends the stream with that error; `rejected`/`unknown`/non-financial results never stop it.

- [ ] **Step 1: Write failing tests** (with a fake `SmsArchive` over a list of synthetic messages built from `test/fixtures/sms.json`, real in-memory engine):
  - `backfill imports newest first and finishes` (progress ends `done`, ledger count = parsed fixtures, `importState().backfillDone`).
  - `backfill resumes from the cursor after an interruption` (archive throws on page 3 → stream errors; second run continues from page 3; total parsed equals a clean run; no duplicates).
  - `cursor advances past pages with nothing admitted` (pages of only non-financial rows; finishes).
  - `catchUp imports only newer messages` (after backfill, add newer rows; catchUp ingests just those; high cursor moves).
  - `catchUp before backfill runs backfill`.
  - `overlapping pages do not duplicate` (archive returns an overlapping row twice across pages, and a second full backfill after resetting the cursors → transaction count unchanged).
  - Benchmark: 10,000 synthetic admitted messages through `backfill` with an in-memory database complete (assert < 120 s; print duration).
- [ ] **Step 2: Run** `dart test test/history_test.dart` — fails (no port).
- [ ] **Step 3: Implement** `history.dart` (page loop) and the facade methods; keep `ingest(List<IncomingSms>)` for the debug sample path.
- [ ] **Step 4: Run** the engine suite and coverage gate — pass; record the benchmark duration in the report.
- [ ] **Step 5: Commit** `feat(engine): paged SMS history backfill and catch-up`.

---

### Task 4: App foundation — dependencies, font, l10n, theme tokens, format, lint test, coverage gate

**Files:**
- Modify: `mobile/pubspec.yaml` (deps: `flutter_riverpod`, `go_router`, `drift`, `sqlite3`, `flutter_secure_storage`, `path_provider`, `flutter_localizations`, `intl`, `fincy_engine: {path: packages/fincy_engine}`; dev: `pigeon`; the `hooks: user_defines: sqlite3: source: sqlite3mc` block; assets `assets/parser/bundle.json`, `assets/fonts/`, `assets/images/`; Geist font family), `mobile/analysis_options.yaml` (add `strict-casts`, `strict-inference`, `strict-raw-types`)
- Create: `mobile/assets/fonts/Geist-Variable.ttf` (Flutter needs TTF/OTF: convert the WOFF2 in `docs/design/fincy-theme/fonts/` with fontTools + brotli in the scratchpad venv; ship `OFL.txt`), `mobile/l10n.yaml`, `mobile/lib/l10n/app_en.arb`
- Create: `mobile/lib/app/theme/{tokens.dart, fincy_colors.dart, fincy_type.dart, fincy_motion.dart, fincy_theme.dart}`, `mobile/lib/app/format.dart`
- Create: `mobile/tool/check_coverage.dart` (copy of the engine's approach; excludes generated files and `lib/l10n/` output with reasons)
- Test: `mobile/test/app/theme_test.dart`, `test/app/format_test.dart`, `test/app/no_raw_style_test.dart`
- Delete: the counter template in `lib/main.dart` and `test/widget_test.dart` (replaced in Task 7)

**Interfaces:**
- Produces: `FincyColors` ThemeExtension (fields for every README token incl. `bg`, `surface`, `surface2`, `surface3`, `line`, `text`, `text2`, `text3`, `accent`, `onAccent`, `accentSoft`, `ink`, `glass`, `glassLine`, `glassHi`, `heroGlass`, `navGlass`, `dmOn`, `dmOff`, `catA`, `catB`, `error`, plus `spend`, `income`, `needsReview`, `transfer`); `FincyTheme.dark()` / `FincyTheme.light()` returning `ThemeData`; `Space` (s4…s48), `Radii` (hero 30, card 26, tile 14, small 12, pill), `FincyDurations` (xs 120, s 200, m 320, l 480 ms), `FincyCurves` (standard, emphasized, accelerate, spring, overshoot as in `MOTION.md` §2), `FincyStagger` (item 45 ms, dot 7 ms); `TextTheme` with Geist and an `amount` style using `FontFeature.tabularFigures()`.
- Produces (`format.dart`): `String formatRupees(Paise amount, {bool paise = false, AmountSign sign = AmountSign.none})` (U+2212 for minus), `String formatIstDate(DateTime utc)`, `String formatIstTime(DateTime utc)`, `DateTime istNow()` helper, `({DateTime fromUtc, DateTime toUtc}) istWeekRangeUtc(DateTime nowUtc)` (Monday–Sunday).
- Values: dark and light tokens exactly as `docs/design/fincy-theme/README.md` and `prototype.html` `:root` blocks (light `bg #EFEFEC`, glass white 82%, `--hero-glass` .66 per #49); error dark `#FF8A80`, light `#B3261E`.

- [ ] **Step 1: Write failing tests** — `format`: `formatRupees(Paise(4238050), paise: true)` → `₹42,380.50`, `₹1,00,00,000` grouping, minus sign is U+2212, IST date for `2026-12-05T18:45Z` → 6 Dec, week range for a Thursday returns that Monday 00:00 IST to next Monday; `theme`: both themes expose `FincyColors` with the README values (spot-check 8 tokens per theme) and Geist; every text/background pair listed in README contrast table ≥ 4.5:1 (compute luminance in the test); `no_raw_style_test`: scans `lib/features/` and `lib/widgets/` for `Color(0x`, `Colors.`, `fontSize:`, `EdgeInsets.all(<digit>` / `EdgeInsets.only(... <digit>` / `EdgeInsets.symmetric(... <digit>` and fails on any hit (passes trivially now, guards later tasks).
- [ ] **Step 2: Run** `cd mobile && flutter test test/app` — fails.
- [ ] **Step 3: Implement**; `flutter gen-l10n` wired via `l10n.yaml` (`generate: true`).
- [ ] **Step 4: Run** `flutter analyze --fatal-infos && flutter test` — pass.
- [ ] **Step 5: Commit** `feat(app): theme tokens, Geist, l10n and money/date formatting`.

---

### Task 5: Encrypted engine bootstrap and core providers

**Files:**
- Create: `mobile/lib/app/bootstrap.dart`, `mobile/lib/app/providers.dart`, `mobile/lib/app/key_store.dart`
- Test: `mobile/test/app/bootstrap_test.dart`

**Interfaces:**
- Produces: `abstract interface class KeyStore { Future<List<int>?> read(String name); Future<void> write(String name, List<int> value); }` with `SecureKeyStore` (flutter_secure_storage, Android encrypted shared prefs / iOS Keychain `first_unlock_this_device`) and an in-memory fake for tests (platform boundary).
- Produces: `Future<AppStart> bootstrap({required KeyStore keys, required Directory dataDir, required String bundleJson})` → `AppStart({FincyEngine engine, bool startedFresh})`. Opens `<dataDir>/fincy.db` with `NativeDatabase.createInBackground(file, setup: (db) { checkCipher(db); db.execute("PRAGMA key = \"x'<64 hex>'\""); })`; creates the 32-byte DB key (`ledger_db_key`) and the 32-byte fingerprint key (`fingerprint_key`) on first run with `Random.secure()`. If the DB file exists but its key is missing or wrong (open fails with `SQLITE_NOTADB`), move the file to `fincy.db.unreadable-<ts>`, start fresh, and return `startedFresh: true`.
- Produces (`providers.dart`): `engineProvider` (overridden at start), `ledgerProvider` (`StreamProvider<List<LedgerEntry>>` from `watchLedger`), `monthSummaryProvider` (family on `(year, month)`, IST current month default), `weekSpendProvider` (Mon–Sun IST, list of 7 `Paise` spent per day + today index, derived from the ledger), `recentDebitsProvider` (last 3 debits for the chooser).

- [ ] **Step 1: Write failing tests** (temp directory, real sqlite3mc via the hook on the host):
  - `database file is encrypted on disk` (open, ingest one synthetic SMS, close; first 16 bytes of `fincy.db` are not `SQLite format 3\0`).
  - `reopens with the stored key` (data survives a second bootstrap).
  - `lost key starts a fresh database` (delete the key from the fake store, bootstrap → `startedFresh`, ledger empty, old file renamed, no throw).
  - `cipher check fails loudly without sqlite3mc` (unit-test `checkCipher` against a fake raw DB reporting no cipher → `StateError`).
  - Providers: `weekSpendProvider sums only this IST week's debits` (fixtures across a Sunday/Monday IST boundary); `recentDebitsProvider returns the three newest debits`.
- [ ] **Step 2: Run** `flutter test test/app/bootstrap_test.dart` — fails.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** analyze + full `flutter test` — pass.
- [ ] **Step 5: Commit** `feat(app): encrypted engine bootstrap and ledger providers`.

---

### Task 6: Shared widgets and signature pieces

**Files:**
- Create in `mobile/lib/widgets/`: `fincy_scaffold.dart`, `amount_text.dart`, `fincy_button.dart`, `list_row.dart`, `section_header.dart`, `states.dart` (`LoadingState`, `EmptyState`, `ErrorState`, `PermissionState`), `fincy_bottom_sheet.dart`, `glass_panel.dart`, `dot_matrix.dart`, `fluted_hero.dart`
- Create: `mobile/assets/images/hero_dark@3x.png`, `hero_light@3x.png` (+ 1x/2x), rendered from `docs/design/fincy-theme/prototype.html` with headless Chrome (art only, no text)
- Test: `mobile/test/widgets/*_test.dart`

**Interfaces:**
- `AmountText(Paise amount, {AmountSign sign, bool paise, AmountSize size})` — tabular figures, semantics label "minus 486 rupees" style, never colour-only.
- `DotMatrix.digits(String text, {double step, double radius, Color? on})` and `DotMatrix.bars(List<int> values, {int rows, int cols, int accentIndex})` — `CustomPainter`; 5×7 glyphs for 0–9 , . copied from the prototype's `G` table; pop-in animation (`stagger.dot`) unless reduced motion; `Semantics(label: <real value>)`.
- `GlassPanel(child, {GlassKind kind})` — `BackdropFilter` blur 22–26 with glass fill/line/top highlight; `GlassKind.solid` fallback (no blur) used when a screen already has two live blurs.
- `FlutedHero(child)` — the hero image per theme with a slow 20 s drift (`AnimatedBuilder`, stops under reduced motion), clipped with the prototype's mask fade.
- `FincyScaffold({body, bottomNav?, floating?})` — the only place reading `MediaQuery.padding`; edge-to-edge; max content width 600; scrolls when keyboard shows.
- States take semantic inputs (title, message, action label + callback).

- [ ] **Step 1: Write failing widget tests** per widget: renders without exception at text scale 2.0, 320×568, both themes, notch insets (top 59 / bottom 34); `AmountText` semantics and minus sign; `DotMatrix.digits('42,380')` paints and exposes label `42,380`; reduced motion (`MediaQuery(disableAnimations: true)`) → no running animation; states show their action and call back.
- [ ] **Step 2: Run** `flutter test test/widgets` — fails.
- [ ] **Step 3: Implement**; render hero images (store the render script as `mobile/tool/render_hero.sh`).
- [ ] **Step 4: Run** analyze + full tests (incl. `no_raw_style_test`) — pass.
- [ ] **Step 5: Commit** `feat(app): shared widgets, glass, dot matrix and fluted hero`.

---

### Task 7: App shell — router, nav, chooser, coming-soon sheet

**Files:**
- Create: `mobile/lib/main.dart` (new), `mobile/lib/app/app.dart`, `mobile/lib/app/router.dart`, `mobile/lib/features/shell/{shell_page.dart, fincy_nav_bar.dart, chooser.dart, coming_soon_sheet.dart}`
- Test: `mobile/test/features/shell_test.dart`

**Interfaces:**
- `main()` → `bootstrap(...)` then `ProviderScope(overrides: [engineProvider.overrideWithValue(start.engine)], child: FincyApp())`; theme follows the system (light/dark).
- Router: `StatefulShellRoute.indexedStack` with branches `/home`, `/insights`, `/budgets`, `/splits`; `/txn/:id` pushed above the shell; `/onboarding` (Task 12). Tab switches use the fade-through (`MOTION.md` §3: 90 ms out accelerate, 240 ms in emphasized).
- Nav: floating glass bar with sliding indicator (overshoot 520 ms) and centre + button. + opens the chooser (scrim, card with "Split a recent payment" + up to 3 `recentDebitsProvider` chips, and a bottom row with Split and Add expense; open 520 ms overshoot, rows 40 ms apart; close reversed 200 ms accelerate; × rotation 45°). A chip opens `/txn/:id`; Split / Add expense open `ComingSoonSheet(feature)` (#54). Tapping a tab or the scrim closes the chooser.

- [ ] **Step 1: Write failing tests** (real in-memory engine with sample fixtures ingested): app starts on Home tab; tapping each tab shows its screen; + opens chooser with the 3 newest debits; chip → transaction detail route; Split → coming-soon sheet; scrim closes chooser; reduced motion → no running animations after a tab tap; layout passes at 320×568 / scale 2.0.
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement** (tab screens may be placeholders until Tasks 8–9; use their final widget names).
- [ ] **Step 4: Run** analyze + full tests — pass.
- [ ] **Step 5: Commit** `feat(app): four-tab shell, nav and + chooser`.

---

### Task 8: Home and transaction detail (live)

**Files:**
- Create: `mobile/lib/features/home/{home_page.dart, hero_card.dart, week_card.dart, recent_list.dart}`, `mobile/lib/features/transactions/transaction_page.dart`
- Test: `mobile/test/features/home_test.dart`, `test/features/transaction_test.dart`

**Interfaces:**
- Home (#49 layout, both themes): greeting row; `FlutedHero` + `GlassPanel` hero with the current IST month's spent (`monthSummaryProvider`), count-up 900 ms ease-out (exact landing), ⇅ swaps to received with label/pill crossfade; Add / ⇅ / Split row (Add, Split → coming soon); "This week" card with `DotMatrix.bars` from `weekSpendProvider` and day labels (today highlighted); "Recent" list from `ledgerProvider` (newest first, lazy), rows open `/txn/:id` with a container transform (500 ms emphasized; back 420 ms).
- States: loading (engine stream not yet emitted), empty (no ledger rows: Android → "Allow SMS access" action routing to onboarding/disclosure; iOS → note that SMS tracking on iPhone comes later), error (stream error → retry), permission-missing (Android, permission not granted and ledger empty).
- Transaction detail: amount with sign, direction, counterparty or UPI id (placeholder "Unknown payee" when absent), bank + `••last4`, method, IST date/time, source "Bank SMS, read on this phone", this payee this month as a dot strip (count and total); "Change category" and "Split this" shown with a coming-soon sheet.

- [ ] **Step 1: Write failing tests**: hero shows the fixture month's spent exactly (`formatRupees`); ⇅ shows received; week card lights today's column; recent list newest first; detail shows bank, last4, IST time; empty / error / loading / permission-missing states each render with their action; very large amount and 60-char payee at 320 dp / scale 2.0 → no exception; dark and light.
- [ ] **Step 2: Run** — fails.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** analyze + full tests — pass.
- [ ] **Step 5: Commit** `feat(app): live Home and transaction detail`.

---

### Task 9: Insights, Budgets and Splits (honest)

**Files:**
- Create: `mobile/lib/features/insights/insights_page.dart`, `mobile/lib/features/budgets/budgets_page.dart`, `mobile/lib/features/splits/splits_page.dart`
- Test: `mobile/test/features/tabs_test.dart`

**Interfaces:**
- Insights: Overview / Spent / Received pill tabs (sliding indicator); the selected month's total in `DotMatrix.digits` with a Geist ₹ (real, `monthSummaryProvider`); below, an `EmptyState` "Categories arrive with the next update" in the dot-pie card frame (no fake pies). Overview shows spent and received side by side.
- Budgets and Splits: titled screens with an `EmptyState` explaining what is coming, styled like the prototype cards. No numbers.

- [ ] **Step 1: Write failing tests**: Insights Spent shows the fixture month total; Received shows income; no category numbers rendered; Budgets/Splits show their empty states; all three pass 320 dp / scale 2.0 / both themes.
- [ ] **Step 2: Run** — fails. **Step 3: Implement.** **Step 4: Run** analyze + full tests — pass.
- [ ] **Step 5: Commit** `feat(app): insights totals and honest budgets and splits screens`.

---

### Task 10: Debug sample data

**Files:**
- Create: `mobile/lib/dev/sample_sms.dart` (synthetic messages copied from `packages/fincy_engine/test/fixtures/sms.json`, dated relative to now across the last 6 weeks), `mobile/lib/dev/debug_menu.dart`
- Modify: Home (a debug-only entry: long-press on the greeting opens the debug menu, compiled only when `kDebugMode`)
- Test: `mobile/test/dev/debug_menu_test.dart`, `mobile/test/app/release_isolation_test.dart`

**Interfaces:**
- `List<IncomingSms> sampleSms(DateTime nowUtc)`; `DebugMenu` with "Load sample SMS" (calls `engine.ingest(sampleSms(...))`, shows the `IngestReport`).
- Rule: only files under `lib/dev/` and the single `if (kDebugMode)` call site may reference `lib/dev/`.

- [ ] **Step 1: Write failing tests**: loading samples fills Home (spent > 0, recent list non-empty); `release_isolation_test` scans `lib/` and fails if any file other than the one allowed call site imports `package:fincy/dev/`, and checks that call site is inside `if (kDebugMode)`.
- [ ] **Step 2–4:** run (fail) → implement → analyze + full tests pass.
- [ ] **Step 5: Commit** `feat(app): debug-only sample SMS loader`.

---

### Task 11: Android native — Pigeon contract, gate and inbox reader

**Files:**
- Create: `mobile/pigeons/platform_contract.dart`, `mobile/tool/gen_contract.dart` (runs Pigeon; `--check` fails on drift)
- Generated (committed): `mobile/lib/platform/contract.g.dart`, `mobile/android/app/src/main/kotlin/com/fincy/fincy/contract/PlatformContract.g.kt`, iOS Swift stub output path as Pigeon requires (host API unimplemented on iOS returns `unsupported`)
- Create (Kotlin, `com.fincy.fincy`): `gate/IngestGate.kt`, `inbox/InboxReader.kt`, `inbox/InboxSource.kt` (interface over `ContentResolver` for tests), `contract/ContractHost.kt`; modify `MainActivity.kt` (register host API; permission request via `registerForActivityResult`)
- Modify: `android/app/src/main/AndroidManifest.xml` (`READ_SMS`; `android:allowBackup="false"`, `android:dataExtractionRules="@xml/data_extraction_rules"`, `android:fullBackupContent="false"`), create `res/xml/data_extraction_rules.xml`; `android/app/build.gradle.kts` (`testImplementation("junit:junit:4.13.2")`, `testImplementation("org.json:json:<latest>")` if needed)
- Test (JVM): `android/app/src/test/kotlin/com/fincy/fincy/IngestGateTest.kt`, `InboxReaderTest.kt`; Dart: `mobile/test/platform/contract_check_test.dart`

**Interfaces:**
- Pigeon `@HostApi() FincyHostApi`: `void applyGatePolicy(GatePolicyWireMsg policy)`; `SmsPermissionStateMsg smsPermissionState()`; `@async SmsPermissionStateMsg requestSmsPermission()`; `void openAppSettings()`; `InboxPageMsg inboxPageBefore(int? beforeId, int limit)`; `InboxPageMsg inboxPageAfter(int afterId, int limit)`. Enums/classes: `SmsPermissionStateMsg { granted, denied, permanentlyDenied, unsupported }`; `GatePolicyWireMsg { String senderPattern; String currencyPattern; List<String> credentialPatterns }`; `InboxSmsMsg { int id; String sender; String body; int receivedAtMillis }`; `InboxPageMsg { List<InboxSmsMsg> admitted; int scanned; int? lowestId; int? highestId }`.
- `IngestGate`: fails closed (admits nothing) until `apply(policy)`; same rules as Dart `GatePolicy` (case-insensitive). Reads a body only after the sender passes.
- `InboxReader(source: InboxSource, gate: IngestGate)`: `pageBefore(beforeId: Long?, limit)` (`_id < before` DESC) and `pageAfter(afterId, limit)` (`_id > after` ASC) over `Telephony.Sms.Inbox` projection `_id, address, body, date`; counts every scanned row; `lowestId/highestId` over all scanned rows.
- Text-carrying types are plain classes (not `data class`); Pigeon `data class` DTOs are built only in `ContractHost.kt` and immediately handed over.
- `permanentlyDenied` = denied and `shouldShowRequestPermissionRationale` false after a prior request.

- [ ] **Step 1: Write failing JVM tests**: `IngestGateTest` loads `../../assets/parser/gate_fixtures.json` (path relative to `android/app`) and asserts every fixture's `admit` (parity with Task 1); fails closed before `apply`; `InboxReaderTest` with a fake `InboxSource`: descending and ascending paging, ids cover non-admitted rows, empty page → `scanned 0`.
- [ ] **Step 2: Run** `cd mobile/android && ./gradlew :app:testDebugUnitTest` — fails.
- [ ] **Step 3: Implement**; generate the contract; `contract_check_test.dart` runs `dart run tool/gen_contract.dart --check` (or compares hashes) so drift fails `flutter test`.
- [ ] **Step 4: Run** Gradle unit tests, `flutter analyze --fatal-infos`, `flutter test` — pass. Confirm `flutter build apk --debug` compiles (build only, no device).
- [ ] **Step 5: Commit** `feat(android): Pigeon contract, SMS gate and inbox reader`.

---

### Task 12: Onboarding, SMS disclosure, history import and catch-up

**Files:**
- Create: `mobile/lib/platform/android_bridge.dart`, `mobile/lib/features/onboarding/{welcome_page.dart, sms_disclosure_page.dart, import_page.dart}`, `mobile/lib/app/import_controller.dart`
- Modify: router (onboarding route and first-run redirect), `main.dart` (lifecycle: catch-up on start and on resume), Home states (permission-missing action)
- Test: `mobile/test/features/onboarding_test.dart`, `test/app/import_controller_test.dart`

**Interfaces:**
- `AndroidBridge implements SmsArchive` over the generated `FincyHostApi` (injected; tests use a fake host API — platform boundary). `pageBefore/pageAfter` convert `InboxSmsMsg` → `IncomingSms(sender, RawText(body), receivedAt: UTC from millis, inboxId: id)`; pushes `engine.gatePolicy.toWire()` via `applyGatePolicy` before the first page; exposes `permissionState()`, `requestPermission()`, `openSettings()`.
- `ImportController` (Riverpod `Notifier<ImportStatus>`): `start()` runs `backfill` (or `catchUp` when `backfillDone`) only when permission is granted; one run at a time; on `AppLifecycleState.resumed` re-checks permission (revoked → stop, status `permissionMissing`) and runs `catchUp`. `ImportStatus` = `idle | running(ImportProgress) | done(ImportProgress) | failed(message) | permissionMissing | unsupported`.
- First run (Android): `/onboarding` Welcome → `SmsDisclosurePage` (text per `GOOGLE_PLAY_COMPLIANCE.md` §2.3: reads bank and payment SMS on this device to track spending; ignores personal messages and OTPs; message text never leaves the phone; what can leave the phone later and only with consent) with "Allow SMS access" (the only trigger for `requestPermission`) and "Not now" → Home. Granted → `ImportPage` (progress "Checked N messages · Found M payments", continue to Home anytime; import keeps running). `permanentlyDenied` → disclosure shows "Open settings" (`openSettings`). First-run flag stored in secure storage.
- iOS: onboarding is Welcome only; `ImportController` status `unsupported`; Home empty state as in Task 8.

- [ ] **Step 1: Write failing tests** (real in-memory engine, fake host API with a synthetic inbox):
  - `disclosure is shown before any permission request` (host API records no request until "Allow SMS access" is tapped; "Not now" reaches Home with no request).
  - `granted permission imports history with progress` (progress text updates; ledger filled; `backfillDone`).
  - `resume catches up new messages` (add newer inbox rows, simulate resume → only those ingested).
  - `revoked permission stops import and keeps data` (revoke mid-run → status `permissionMissing`, ledger rows unchanged, Home shows permission-missing).
  - `permanently denied shows Open settings`.
  - `iOS shows no SMS step`.
  - Layout passes at 320 dp / scale 2.0 / both themes for all three pages.
- [ ] **Step 2–4:** run (fail) → implement → analyze + full tests pass.
- [ ] **Step 5: Commit** `feat(app): SMS disclosure, history import and catch-up on open`.

---

### Task 13: CI, coverage gate and docs

**Files:**
- Modify: `.github/workflows/ci.yml` (mobile job: `dart run tool/gen_contract.dart --check`; `flutter test --coverage` + `dart run tool/check_coverage.dart`; a Java 17 setup and `./gradlew :app:testDebugUnitTest` in `mobile/android`), root `package.json` `test` script (add the app coverage check and Gradle unit tests)
- Modify docs: `docs/ARCHITECTURE.md` §2 (current state: app shell, encrypted DB, history import built; move items out of "planned"), §3 (stack line done), §4 (InboxReader/IngestGate/contract built; receiver still planned); `docs/UI_RULES.md` §2 (token names as built, error token); `docs/design/fincy-theme/README.md` (error token row, Geist approved); `docs/TESTING_CHECKLIST.md` (history import, encryption, disclosure checks); `docs/REVIEW_CHECKLIST.md` (`gen_contract --check`, schema migration + dump on schema change); `docs/COMMON_FOOTSHOTS.md` (anything hit during the build); `docs/STATUS.md` (Built, In progress, Next up, session log)

- [ ] **Step 1:** Bring app coverage to 100% of hand-written Dart (excluding generated code with reasons in `_excluded`); add missing tests where needed (no implementation-detail tests).
- [ ] **Step 2: Run** `npm run analyze` and `npm test` from the root and the Gradle unit tests — all pass.
- [ ] **Step 3:** Update the docs listed above (short, factual).
- [ ] **Step 4: Commit** `chore: CI checks, app coverage gate and docs for milestone 1`.
