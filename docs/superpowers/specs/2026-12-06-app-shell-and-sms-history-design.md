# Design: app shell, theme, live ledger and Android SMS history

Date: 2026-12-06. Decisions: #53 (theme and Geist approved; app shell first), #54 (live where real, honest elsewhere), #55 (Android history import plus catch-up on open), #56 (encrypted ledger database). Binding docs: `UI_RULES.md`, `CODING_RULES.md`, `ARCHITECTURE.md` §1–§6, `GOOGLE_PLAY_COMPLIANCE.md` §2.3–2.4, `SECURITY.md`, `docs/design/fincy-theme/` (README tokens, `MOTION.md`, `prototype.html` as the visual reference).

## Why

The engine turns bank SMS into a ledger, and the design is approved, but the app is still Flutter's counter template. The owner wants Fincy running for real: the approved look, real data on Home, and the user's whole SMS history imported on Android so the ledger is useful from the first day.

## Goals

1. The Fincy design system in Flutter: tokens, Geist, motion tokens and the signature building blocks (glass, fluted hero, dot matrix), in dark and light.
2. The app shell: four tabs (Home, Insights, Budgets, Splits), the floating nav with the + button and chooser, routing and the five screen states from `UI_RULES.md` §5.
3. Home and transaction detail live from the engine.
4. Android: the first run imports the whole SMS inbox through the native gate, newest first, with a progress screen; every app open catches up on new messages since the last cursor.

## Non-goals

- Live SMS while the app is closed (`RECEIVE_SMS`, `SmsReceiver`, `PendingQueue`, WorkManager drain): the next milestone.
- Categories, budgets, splits, manual entry and sync: their engine and backend work is not built yet, so their screens show honest empty states (#54).
- Notification listener, iOS Shortcuts ingestion and statement import.
- Sign-in and the backend.

## Anti-goals

- Fake numbers anywhere in a release build.
- Any message text leaving the native gate except bank-style messages, or being stored, logged or sent anywhere (`ARCHITECTURE.md` §10, #6).
- Asking for `READ_SMS` before the in-app disclosure, or making the app unusable when it is declined (`GOOGLE_PLAY_COMPLIANCE.md` §2.3).
- Re-scanning the whole inbox on every open (`COMMON_FOOTSHOTS.md`).

## Approaches considered

| Approach | Trade-off | Chosen |
|---|---|---|
| Live where real, honest empty states elsewhere | Real data only; some tabs look sparse until their features land | **Yes (#54)** |
| Prototype-exact with placeholder data | Demo-ready, but fake data paths to remove later | No |
| Foundation only, hide unbacked tabs | Smallest; the app looks half-built | No |
| History import plus catch-up on open | No background work; the ledger is current whenever it is opened | **Yes (#55)** |
| Plus a live background receiver | Instant updates; background and OEM battery complexity | Next milestone |

## Part 1: app shell, theme and live ledger

### 1.1 Stack and structure

The stack named in `ARCHITECTURE.md` §3, recorded here as used: Riverpod for state, GoRouter for navigation (`StatefulShellRoute` for the four tabs), Drift with `sqlite3_flutter_libs` for the engine database file, `flutter_secure_storage` for the engine fingerprint key, `path_provider` for the database path, `flutter gen-l10n` with English ARB files. Folders as in `ARCHITECTURE.md` §3: `lib/app/` (bootstrap, providers, router, theme, format), `lib/widgets/`, `lib/features/<feature>/`, `lib/platform/android_bridge.dart` (Part 2), `lib/dev/` (debug only).

### 1.2 Theme (`lib/app/theme/`)

- Tokens from `docs/design/fincy-theme/README.md` and decisions #44 and #49: background, surfaces, lines, text levels, Fincy Teal, on-accent, accent-soft, ink, glass fills and lines, dot-matrix on and off, and the category inks `--cat-a` and `--cat-b`. Exposed through `ColorScheme` plus a `FincyColors` ThemeExtension (with `spend`, `income`, `needsReview`, `transfer` from `UI_RULES.md` §2).
- Type: Geist (bundled from `docs/design/fincy-theme/fonts/`, OFL, licence file shipped), `TextTheme` roles with the prototype's sizes, and an `amount` style with tabular figures.
- `Space` (4–48), `Radii` (hero 30, card 26, tile 14, pill full), and motion tokens from `MOTION.md` §2 as `FincyDurations` and `FincyCurves`, including `stagger.item` and `stagger.dot`.
- Reduced motion: every animation checks `MediaQuery.disableAnimations` and falls back to a fade of 150 ms or less, or no animation.
- An error colour token is added, because `UI_RULES.md` needs one (open in the theme README).

### 1.3 Shared widgets (`lib/widgets/`)

The `UI_RULES.md` set (`FincyScaffold`, `AmountText`, `FincyButton` variants, `ListRow`, `SectionHeader`, `EmptyState`, `ErrorState`, `LoadingState`, `FincyBottomSheet`) plus the signature pieces:

- `GlassPanel`: blur with the glass fill, line and top highlight. At most two live blur layers on screen (`MOTION.md` §4); a solid-surface fallback.
- `FlutedHero`: the teal-and-graphite sculpture behind reeded glass. A pre-rendered image per theme, allowed by `MOTION.md` §4, rendered from the prototype at 3x. The slow drift is a gentle transform of the image and stops under reduced motion.
- `DotMatrix`: a `CustomPainter` for the 5×7 dot digits and dot bars (the prototype's `dmText` and `dmBars`), with the pop-in animation and screen-reader labels carrying the real value.
- `IslandToast` is not needed yet (no save actions); left for later.

### 1.4 Shell and navigation

- Four tabs in the floating glass nav with the centre + button; tab changes use the fade-through transition (`MOTION.md` §3).
- The + chooser: a glass card with "Split a recent payment" and the last 3 debits from the ledger as chips, plus Split and Add expense as its bottom row (the final prototype layout). In this milestone, tapping a payment chip opens that transaction's detail; Split and Add expense open a sheet saying they arrive in a coming update (#54).
- Transaction detail opens from a row with the container transform (`MOTION.md` §3).

### 1.5 Screens

| Screen | Content in this milestone |
|---|---|
| Home | Light or dark layout from the prototype (#49): greeting, fluted hero with the month's spent amount (swap ⇅ to received, count-up), Add / ⇅ / Split row (Add and Split open the "coming" sheet), this week's dot chart from the ledger (spent per day, today in teal), recent payments (newest first) |
| Transaction detail | Amount, direction (minus or plus sign plus colour), counterparty or UPI id, bank and last four, method, IST date and time, source "Bank SMS, read on this phone", this payee this month as a dot strip. Change category and Split this are shown as coming |
| Insights | Overview / Spent / Received tabs; the month total in dot digits (real, from `monthSummary`); category pies replaced by an empty state ("Categories arrive with the next update") until classification exists |
| Budgets, Splits | Empty states that explain what is coming, in the design's style |
| Onboarding and permission (Part 2) | See Part 2 |

Every screen has the five states. Content needs the ledger: before any data, Home shows the empty state with the way to get data (Android: allow SMS; iPhone: a note that SMS setup comes in a later update).

### 1.6 Engine bootstrap (`lib/app/bootstrap.dart`)

- Open `FincyEngine` once at start in a background isolate executor (`NativeDatabase.createInBackground`) on `<app support dir>/fincy.db`, with the parser bundle from `assets/parser/bundle.json` and a 32-byte fingerprint key from secure storage (generated on first run).
- **The database is encrypted from the first build (#56):** SQLite3MultipleCiphers via the `sqlite3` hook option (`hooks: user_defines: sqlite3: source: sqlite3mc` in the app pubspec; no `sqlcipher_flutter_libs`, drift ≥ 2.32). A 32-byte random key is created on first run and kept in secure storage (Keystore/Keychain); `NativeDatabase.createInBackground(file, setup: …)` runs `PRAGMA key` before drift uses the file, and a startup check fails loudly if the cipher is missing. Losing the key means the database cannot be opened: the app then starts a fresh database and re-imports history (Android), and says so. Tests prove the file on disk is not readable as plain SQLite.
- Providers: the engine, `watchLedger()`, `monthSummary(year, month)` for the current IST month, and derived week and payee aggregates computed in Dart from ledger entries.

### 1.7 Debug sample data

`lib/dev/` holds synthetic bank SMS copied from the engine's test fixtures (never real messages) and a debug-only "Load sample SMS" entry in a hidden debug menu. It is reachable only behind `kDebugMode`, so release builds tree-shake it away; a test checks that release code paths do not reference `lib/dev/`.

## Part 2: Android SMS history import

### 2.1 Flow

1. **First run on Android:** Welcome, then the **SMS disclosure screen** with the exact points from `GOOGLE_PLAY_COMPLIANCE.md` §2.3 and the button "Allow SMS access" (plus "Not now"). Only that button triggers the system `READ_SMS` prompt.
2. **Granted:** the import screen shows progress ("Checked 4,120 messages · Found 312 payments"), newest first, so Home fills in from the most recent months first. The user can leave the screen; the import continues while the app is open and resumes from its cursor on the next open.
3. **Declined or "Not now":** the app is fully usable. Home shows the permission-missing state with "Allow SMS access" (back to the disclosure) and, on later Android versions, a link to system settings when the prompt can no longer be shown.
4. **Every app open (and resume):** if the permission is granted and the history import has finished, catch up on messages newer than the high-water mark. If the import is unfinished, continue it.
5. **Revoked permission:** detected on resume; imports stop and Home shows the permission-missing state. Existing ledger data stays.

### 2.2 Native side (Kotlin, `android/app/src/main/kotlin/com/fincy/fincy/`)

- **`InboxReader`:** stateless paging of `Telephony.Sms.Inbox` by `_id` with two queries: backfill (`_id < before`, descending) and catch-up (`_id > after`, ascending), page size 200. Projection `_id`, `address`, `body`, `date` only.
- **`IngestGate`** (as `ARCHITECTURE.md` §4): fails closed until Dart pushes the `GatePolicy` from the bundle. Admits only alphanumeric senders (a phone-number sender's body is never read), requires a currency token, rejects credential shapes (OTP). Non-admitted messages are only counted.
- **Pigeon contract** in `pigeons/platform_contract.dart` (the only contract, #9): `applyGatePolicy`, `readSmsPermissionState`, `inboxPageBefore(cursor, limit)`, `inboxPageAfter(cursor, limit)`. A page returns the admitted messages (`id`, `sender`, `body`, `receivedAtMillis`), the counts of scanned and skipped messages, and the next cursor. Text-carrying DTOs are built only in `contract/ContractHost.kt`; no Kotlin type holding message text is a `data class`.
- The manifest declares `READ_SMS` only. `RECEIVE_SMS` and the receiver come with live ingestion.

### 2.3 Engine additions (`packages/fincy_engine`)

- An `SmsArchive` port (in `lib/src/ports.dart`, as planned): page before or after a cursor.
- `backfill(SmsArchive, {pageLimit})` and `catchUp(SmsArchive)` on the facade, returning a stream of progress (`scanned`, `admitted`, `parsed`, `duplicates`, `done`). Cursors (backfill low-water mark, catch-up high-water mark) live in a `cursors` table and are written in the same transaction as the events of that page (`ARCHITECTURE.md` §6). Both stop at the first failure; the cursor reaches only the last contiguous success.
- Events carry the inbox `_id` as identity (`COMMON_FOOTSHOTS.md`: live and inbox copies differ), so a later live receiver cannot double-ingest.
- Performance target: a 10,000-message inbox imports in under 2 minutes on a low-end phone (open question #10); measured with a synthetic 10k fixture in a Dart benchmark test, not on a device.

### 2.4 iPhone

No SMS history exists on iOS. Onboarding on iPhone skips the SMS step; Home's empty state says SMS tracking on iPhone arrives with the Shortcuts setup in a later update.

## Testing (per `CODING_RULES.md` §4 and `UI_RULES.md` §6; no emulator or device)

- Engine: unit and integration tests with an in-memory database and a fake `SmsArchive`: newest-first backfill, resume from the cursor, catch-up after backfill, stop at the first failure, duplicates by inbox id, 10k benchmark. 100% coverage stays.
- App: widget tests for every screen in all five states, both themes, insets (notch 59/bottom 34), text scale 2.0, 320×568, very large amounts and long names; the disclosure screen (button required; "Not now" leaves a usable app); import progress; the chooser; the raw-colour lint test from `UI_RULES.md` §6. Providers tested against a real in-memory engine, not mocks of Fincy code.
- Kotlin: JVM unit tests for `IngestGate` (sender rule, currency token, credential shapes; gate-parity fixtures with Dart) and `InboxReader` paging logic behind a small cursor interface. No device.
- Existing checks stay green: `npm run analyze`, `npm test`, engine coverage gate, CI.

## Builder answers (controller's calls, 2026-12-06)

1. **Page ingest:** `backfill` and `catchUp` ingest one page per Drift transaction, together with that page's cursor. `ingestOne` gets a transaction-scoped form the page loop calls; per-message work stays as it is unless the 10k benchmark misses the target. **A failure is a thrown exception only.** `rejected`, `unknown` and non-financial results are recorded as today and the import continues.
2. **Schema:** add a `cursors` table as schema version 2 with a real v1→v2 migration and an upgrade test, and dump the schema baseline (STATUS "Next up"), even though no build has reached users, so the migration discipline starts now. Seeding: the first backfill page sets the high-water mark to the highest `_id` it saw; the low-water mark moves down with each page.
3. **Identity:** no new scheme. Dedup by inbox `_id` first, then the keyed fingerprint; a fingerprint hit fills in the missing `_id` (`COMMON_FOOTSHOTS.md`). Reinstalls and restored inboxes dedupe through the fingerprint.
4. **Week chart:** IST days, the current Monday-to-Sunday week (as in the prototype), today in teal; month boundaries in IST as the engine does.
5. **Native contract:** add `pigeon` as a dev dependency; generated Dart and Kotlin are committed and checked in CI (`gen_contract --check`, `REVIEW_CHECKLIST.md`). The contract also has `requestSmsPermission()` (the activity handles the request and the "don't ask again" case via `shouldShowRequestPermissionRationale`) and `openAppSettings()`. No `permission_handler` dependency. JVM unit tests use JUnit in the app's Gradle test source set.
6. **Backups:** `android:allowBackup="false"` and data-extraction rules that exclude the database and secure storage (`SECURITY.md` §8 STORAGE).
7. **Error colour:** taken from the prototype's `.sp-err` values (dark `#FF8A80`, light `#B3261E`), contrast-checked, added to the theme README.
8. **Hero images:** rendered from `prototype.html` with headless Chrome at 3x (the same tool as `render.sh`).

## Left to the builder

- Exact provider breakdown and file split inside each feature.
- Rendering the fluted hero images from the prototype (resolution, crop per theme).
- Page size tuning within 100–500 and progress throttling.
- Copy for empty states and the import screen, within sentence case and the tone of the prototype.
