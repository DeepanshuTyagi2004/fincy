# Gmail, notifications, linked payments and ledger polish — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Gmail and Android notification sources reconciled with SMS, linked-payment clubbing, a month calendar with tappable charts, colour-coded top spends, redesigned pattern cards and a merchant logo library.

**Architecture:** The pure-Dart engine (`mobile/packages/fincy_engine`) gains channels, two ingest entry points, a cross-channel merge and linked-payment groups (schema v7, v8). The Flutter app adds a Gmail client over `http` with tokens from `google_sign_in`, an Android `NotificationListenerService` behind Pigeon, and the UI changes.

**Tech Stack:** Flutter (Riverpod 3, GoRouter 17, Drift), `google_sign_in` ^7.2.0, `http`, Kotlin, Pigeon 27, `flutter_svg` (new), Simple Icons (CC0, generator script only).

**Spec:** `docs/superpowers/specs/2026-12-08-gmail-and-ledger-polish-design.md`

## Global Constraints

- Read `docs/CODING_RULES.md`, `docs/UI_RULES.md` (colours via `context.fincyColors`, not `context.tokens`), `docs/COMMON_FOOTSHOTS.md` before coding.
- 100% line coverage gate for app (`mobile/tool/check_coverage.dart`) and engine. Every new `lib/` file must be imported and covered.
- Money is `Paise`; time stored UTC, days are IST days.
- Message text only in `RawText`; never log, store or send email/notification text, subjects or sender lists to the backend, analytics or crash reports.
- Strings in `mobile/lib/l10n/app_en.arb` with `@key` descriptions.
- Routes: constants in `mobile/lib/app/routes.dart`, GoRoutes in `router.dart`.
- Do not launch an emulator or device. Agents run only their own test files: app `cd mobile && flutter test <files>`; engine `cd mobile/packages/fincy_engine && dart test <files>`; Android `cd mobile/android && ./gradlew :app:testDebugUnitTest`. Run `flutter analyze --fatal-infos` (app) / `dart analyze --fatal-infos` (engine) before committing. The controller runs the full suite.
- Drift: regenerate with `dart run build_runner build -d` in the engine; add a schema snapshot (`dart run drift_dev schema dump` + `schema generate`, as for v6) and a migration test case.
- Pigeon: edit `mobile/pigeons/platform_contract.dart`, run `dart run tool/gen_contract.dart` from `mobile/`.
- Commit messages: Conventional Commits, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Update the docs your task touches in the same commit (ARCHITECTURE §2/§6-§9, SECURITY, GOOGLE_PLAY_COMPLIANCE, UI_RULES, checklists).

## Review Focus

1. Same payment from SMS and email with no reference → exactly one row (Task 1 test `merges email into SMS without reference`).
2. Two same-amount SMS payments, then one email → no merge, email row unsure (Task 1 test `ambiguous email stays separate and unsure`).
3. Clubbed net of 0 (₹600 out, ₹600 back) → month spend excludes both, entry shows "Settled · ₹0" (Task 5 test `clubbed zero-net group leaves totals`).
4. Gmail consent revoked outside Fincy → sync shows "Reconnect Gmail", no crash, no data loss (Task 7 test `revoked token asks to reconnect`).
5. Month calendar at 320 dp and 200% text scale → no overflow (Task 2 widget test `calendar fits narrow large text`).

---

## Wave 1 (parallel)

### Task 1: Engine channels, email and notification ingest, cross-channel merge (schema v7)

**Files:**
- Create: `lib/src/ingest/incoming_email.dart`, `lib/src/ingest/incoming_notification.dart`, `lib/src/ingest/channel.dart`, `lib/src/reconcile/cross_channel.dart`
- Modify: `lib/src/store/tables.dart`, `lib/src/store/database.dart` (v7 migration), `lib/src/pipeline/ingest.dart`, `lib/src/parse/bundle.dart`, `lib/src/parse/parser.dart`, `lib/src/engine.dart`, `lib/fincy_engine.dart` exports, `mobile/assets/parser/bundle.json` (v3)
- Test: `test/email_ingest_test.dart`, `test/notification_ingest_test.dart`, `test/cross_channel_test.dart`, `test/migration_test.dart`, `test/fixtures/email.json`, `test/fixtures/notifications.json`
(all paths under `mobile/packages/fincy_engine/` except the asset)

**Interfaces:**
- Produces:
  - `enum Channel { sms, email, notification }`
  - `class IncomingEmail { final String messageId; final String from; final RawText subject; final RawText body; final DateTime receivedAt; }` (UTC asserted)
  - `class IncomingNotification { final String key; final String packageName; final RawText title; final RawText text; final DateTime postedAt; }`
  - `FincyEngine.ingestEmails(List<IncomingEmail>) → Future<IngestReport>`; `FincyEngine.ingestNotifications(List<IncomingNotification>) → Future<IngestReport>`; both run `reclassify()` once at the end.
  - `FincyEngine.emailSenderQuery() → Future<List<String>>` (bundled addresses + user ones, lower-case, deduped).
  - `FincyEngine.watchUserEmailSenders() → Stream<List<String>>`, `addEmailSender(String address)`, `removeEmailSender(String address)` (validates `x@y.z` shape, lower-cases).
  - `FincyEngine.deleteEmailOnlyTransactions() → Future<int>` (rows whose every event is `Channel.email`).
  - `LedgerEntry.channels: Set<Channel>`.
  - Schema v7: `source_events.channel` text default `'sms'`, `source_events.external_id` nullable, unique index `(channel, external_id)`; table `email_senders(address PK, bank_id nullable, added_at)`.
  - Bundle v3: `banks[].emailSenders: [address|@domain]`, top-level `notificationApps: [{package, app, bank?}]`, template `channels` (default `["sms"]`).

- [ ] **Step 1: Failing tests.** `email_ingest_test.dart`: `parses HDFC UPI debit email` (fixture body → one spend row, amount, account last 4, counterparty, `channels == {Channel.email}`); `skips non-bank sender` (unknown from, no user sender → nonFinancial count 1, no row); `user-added sender read by generic reader is unsure`; `same messageId twice is a duplicate`. `notification_ingest_test.dart`: `parses Google Pay paid notification`; `ignores package not in notificationApps`; `OTP notification rejected`. `cross_channel_test.dart`: `merges email into SMS without reference` (SMS 10:00 ₹499 debit HDFC ••1234 then email 10:20 same → 1 row, channels {sms,email}); `ambiguous email stays separate and unsure` (two SMS ₹499 at 10:00 and 10:05 → email at 10:20 makes a third row, unsure); `notification outside 15 min not merged`; `reference match wins over window`; `SMS fields win, email fills null counterparty`. `migration_test.dart`: v6→v7 keeps rows, channel defaults to sms.
- [ ] **Step 2: Run** `dart test test/email_ingest_test.dart test/notification_ingest_test.dart test/cross_channel_test.dart test/migration_test.dart` → FAIL.
- [ ] **Step 3: Implement.** Email sender resolves bank by exact address or `@domain` match; templates filtered by `channels`; fall back to generic reader. Cross-channel windows: email 6 h, notification 15 min; candidate rule from spec (amount, direction, bank equal or one unknown, last 4 equal or one missing, exactly one candidate, candidate not already holding an event of the same channel). Add email templates for at least HDFC, SBI, ICICI, Axis, Kotak UPI/card debit and credit alerts, and notification templates for Google Pay, PhonePe, Paytm ("paid to", "received from", "₹X sent"). Mark email addresses in the bundle `"verified": false` where not confirmed.
- [ ] **Step 4: Run** the same tests plus `dart test` for the full engine once, then `dart run coverage:test_with_coverage && dart run tool/check_coverage.dart` → PASS, 100%.
- [ ] **Step 5: Commit** `feat(engine): email and notification channels with cross-channel merge`.

### Task 2: Month calendar card and full-screen calendar

**Files:**
- Create: `mobile/lib/features/calendar/month_calendar_card.dart`, `calendar_page.dart`, `month_grid.dart`, `calendar_providers.dart`; `mobile/lib/app/theme/calendar_tokens.dart`
- Modify: engine `lib/src/insights/period.dart`, `lib/src/engine.dart` (`dailySpend`); `mobile/lib/features/home/home_page.dart` (replace `WeekCard`); delete `week_card.dart` and `weekSpendProvider` if unused; `routes.dart` (`calendar = '/calendar'`, `calendarOf(int year, int month, {int? day})` → `/calendar?m=YYYY-MM&d=DD`); `router.dart`; `app_en.arb`; `docs/UI_RULES.md` week-graph section → calendar.
- Test: engine `test/daily_spend_test.dart`; app `test/features/calendar/*_test.dart`

**Interfaces:**
- Produces: `FincyEngine.dailySpend(DateTime fromUtc, DateTime toUtc) → Future<Map<DateTime, Paise>>` (key = IST midnight as UTC instant of that IST day; spend class only, transfers/card bills excluded, effective classes); `monthSpendProvider(YearMonth)` (family) and `Routes.calendarOf`.
- Levels: reuse habits `heatLevel` (0-4) and its colours.

- [ ] **Step 1: Failing tests.** Engine `daily spend sums spend by IST day` (23:30 IST and 00:30 IST next day land on two days; income and transfer excluded). App: `card shows month name, total and lit dots`; `today is ringed and future days dim`; `tapping the card opens /calendar for this month`; `calendar page swipes to previous month`; `tapping a day lists that day's transactions with TransactionRow`; `empty day shows "No spending"`; `calendar fits narrow large text` (320×640, `textScaler 2.0`, no overflow); month starts on Monday, Feb 2027 (28 days) and a 6-week month render.
- [ ] **Step 2: Run** the new tests → FAIL.
- [ ] **Step 3: Implement.** Card: header (month, total), Mon-Sun labels, 5-6 rows of dots in `AspectRatio`-bounded cells (no fixed heights that clip). Page: grid fills width, cell = date number + dot + compact amount (`FittedBox.scaleDown`), selected day lists transactions from `watchLedger()` filtered by IST day. Shows "Reading your messages" until settled (#95).
- [ ] **Step 4: Run** tests + `flutter analyze --fatal-infos` → PASS.
- [ ] **Step 5: Commit** `feat(app): month calendar replaces the week graph`.

### Task 3: Colour-coded top spends and pattern cards redesign

**Files:**
- Modify: `mobile/lib/features/insights/top_spends.dart`, `pattern_rows.dart`, `patterns_section.dart`, `habits_page.dart` (remove `_AskRow`, use shared card), `mobile/lib/features/transaction/txn_tile.dart` (only if a reusable entry point is needed), `app_en.arb`, `docs/UI_RULES.md`
- Test: `mobile/test/features/insights/top_spends_test.dart`, `pattern_rows_test.dart`, `habits_page_test.dart`

**Interfaces:**
- Consumes: `TopSpend {payee, merchantName?, category, total, count, latestTxnId}`; needs merchant colour → add `TopSpend.merchantId` and `merchantColor` (int?) in engine `period.dart` if missing.
- Produces: `PatternAskCard` (public, used by patterns section and habits page), `PatternAutoRow`, `HabitTile`.

- [ ] **Step 1: Failing tests.** `top spend row uses TxnTile with brand colour`; `top spend without merchant uses neutral tile`; `ask card shows stat chips and full-width Yes and Not this`; `Yes without category opens picker`; `auto row switch turns pattern off`; `habit tile shows big number`; `habits page uses PatternAskCard`; large-text (2.0) ask card stacks buttons without overflow.
- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.** Ask card: `FincyCard` with inner padding, lit category tile (`litCard`), title `titleMedium`, stat chips (count, typical amount, time window) from `patternFacts`, "Goes to {category}" pill, `Row` of two `Expanded` buttons (primary "Yes, {category}", ghost "Not this"); stack vertically at text scale ≥ 1.5. Auto: row with `Switch`. Habits: 2-column tiles with `DotDigits` number.
- [ ] **Step 4: Run** tests + analyze → PASS.
- [ ] **Step 5: Commit** `feat(insights): coloured top spends and pattern cards`.

### Task 4: Merchant logo library

**Files:**
- Create: `mobile/tool/gen_merchant_logos.dart` (reads `assets/parser/merchants.json`, a mapping `tool/merchant_logo_slugs.json` of merchant id → Simple Icons slug, copies SVGs from a local `simple-icons` checkout path given as an argument into `assets/merchants/logos/<id>.svg`, writes `lib/app/merchant_logos.g.dart` with `const bundledMerchantLogos = {...}`), `mobile/assets/merchants/LICENSE.md` (CC0 note + trademark note)
- Modify: `mobile/lib/app/merchant_logo.dart` (`.svg` path), `mobile/lib/features/transaction/txn_tile.dart` (draw `SvgPicture.asset` tinted with `TxnColors.initialOn(brand)` on the brand tile; fallback initial), `mobile/pubspec.yaml` (`flutter_svg`, asset dir), `mobile/tool/check_coverage.dart` (exclude `.g.dart` if needed)
- Test: `mobile/test/app/merchant_logo_test.dart`, `mobile/test/features/transaction/txn_tile_test.dart`

**Interfaces:**
- Produces: `merchantLogoAsset(String id, {Set<String> bundled = bundledMerchantLogos}) → String?` returning `assets/merchants/logos/<id>.svg`.

- [ ] **Step 1:** Get Simple Icons: `npm pack simple-icons` into the scratchpad, untar, pass its `icons/` dir to the tool. Map every merchant in `merchants.json` that Simple Icons covers (check slugs exist; do not guess). Check `flutter_svg` current API via Context7.
- [ ] **Step 2: Failing tests.** `logo asset path for bundled id`; `null for unbundled id`; `tile draws SvgPicture tinted with initialOn`; `every bundled id has an asset file` (reads the asset dir).
- [ ] **Step 3: Run** → FAIL. **Step 4: Implement** and generate. **Step 5: Run** → PASS, analyze clean.
- [ ] **Step 6: Commit** `feat(app): bundled merchant logo library`.

## Wave 2 (parallel, after Wave 1 merges)

### Task 5: Engine linked-payment groups (schema v8)

**Files:**
- Create: `lib/src/classify/linked_groups.dart`
- Modify: `tables.dart`, `database.dart` (v8), `pipeline/classify_all.dart`, `classify/classifier.dart`, `insights/period.dart`, budgets and patterns aggregates that sum amounts, `engine.dart`, exports
- Test: `test/linked_groups_test.dart`, `test/migration_test.dart`, existing insights/budget tests extended

**Interfaces:**
- Produces: tables `txn_groups(id, member_key unique, status, created_at, decided_at)`, `txn_group_members(group_id, txn_id)`; `txn_classification.group_id` nullable, `group_role` (`anchor|member`) nullable, `effective_amount_paise`, `effective_direction`; `LedgerClass.grouped` (excluded from totals); `class LinkSuggestion { int id; String counterparty; List<LedgerEntry> members; Paise net; Direction netDirection; }`; `watchLinkSuggestions() → Stream<List<LinkSuggestion>>`; `clubGroup(int id)`, `keepSeparate(int id)`, `unclub(int id)`; `groupDetail(int id) → Future<LinkSuggestion?>`; `LedgerEntry.groupId`, `LedgerEntry.groupStatus` (`suggested|clubbed|null`), `LedgerEntry.amount` is effective.
- Rule: 2-8 txns, same counterparty key (UPI id else normalised payee), both directions, each gap ≤ 72 h, span ≤ 7 days, no transfers or card bills, not excluded.

- [ ] **Step 1: Failing tests.** `owner example forms one suggestion` (+2000, −600, +600 over 2 days); `same direction only is no group`; `gap over 72 h splits`; `transfer member excluded`; `club counts net once` (month income 2000, spend 0); `clubbed zero-net group leaves totals` (−600 then +600: spend 0, income 0, entry net 0); `keep separate is remembered after reclassify`; `new member re-suggests`; `unclub restores`; `top spends, heatmap, dailySpend, budgets use effective amounts`; migration v7→v8.
- [ ] **Step 2: Run** → FAIL. **Step 3: Implement** in `classifyAll` (groups recomputed every run, decisions keyed by `member_key`). **Step 4: Run** full engine + coverage → PASS.
- [ ] **Step 5: Commit** `feat(engine): linked payment groups`.

### Task 6: Android notification listener

**Files:**
- Create: `mobile/android/app/src/main/kotlin/com/fincy/fincy/notify/FincyNotificationListener.kt`, `NotificationAllowlist.kt`, `NotificationQueue.kt` (app-private `noBackupFilesDir`, JSON lines, cap 500, drop oldest), `NotificationGate.kt` (reuse `IngestGate` rules); `mobile/lib/app/notification_ingest.dart` (drain on app open/resume → `engine.ingestNotifications`); `mobile/lib/features/onboarding/notif_access_page.dart`; Settings section `PaymentNotificationsSection`
- Modify: `AndroidManifest.xml` (service, `BIND_NOTIFICATION_LISTENER_SERVICE`, `exported=true` with that permission), `pigeons/platform_contract.dart` (`notificationAccessState() → bool`, `openNotificationAccessSettings()`, `drainNotifications(int limit) → List<NotificationDto>` where `NotificationDto {key, packageName, title, text, postedAtMillis}`), `ContractHost.kt`, `auth_state.dart` (`OnboardingStep.notifAccess` after `email`; Task 7 adds `email` — if Task 7 is not merged, add both enum values here and Task 7 fills the page), `onboarding_flow.dart` (`notifAccess` Android only), `routes.dart`, `router.dart`, `import_lifecycle.dart`, `settings_pages.dart`, `app_en.arb`, `docs/GOOGLE_PLAY_COMPLIANCE.md` §3, `docs/SECURITY.md`, `docs/ARCHITECTURE.md`
- Test: Gradle `NotificationAllowlistTest`, `NotificationQueueTest`, `NotificationGateTest`; app `test/app/notification_ingest_test.dart`, `test/features/onboarding/notif_access_page_test.dart`, settings test

**Interfaces:**
- Consumes: `FincyEngine.ingestNotifications`, `IncomingNotification` (Task 1).
- Allowlist (verify package names): `com.google.android.apps.nbu.paisa.user`, `com.phonepe.app`, `net.one97.paytm`, `in.org.npci.upiapp`, `com.dreamplug.androidapp`, `in.amazon.mShop.android.shopping`, `com.snapwork.hdfc`, `com.sbi.lotusintouch`, `com.csam.icici.bank.imobile`, `com.axis.mobile`, `com.msf.kbank.mobile`, `indwin.c3.shareapp`. Must match `bundle.json` `notificationApps`. Never an SMS app.

- [ ] **Step 1: Failing tests.** Gradle: `allowlist rejects sms apps and unknown packages`; `queue caps at 500 dropping oldest`; `queue survives restart`; `gate drops OTP and no-amount`. App: `drain on resume ingests and clears`; `no access shows nothing`; onboarding page `allow opens notification settings` and `not now advances`; settings row reflects state.
- [ ] **Step 2: Run** → FAIL. **Step 3: Implement**, regenerate Pigeon. **Step 4: Run** Gradle + app tests + analyze → PASS.
- [ ] **Step 5: Commit** `feat(android): payment app notification listener`.

### Task 7: Gmail link, client, sync, onboarding and settings

**Files:**
- Create: `mobile/lib/app/gmail/gmail_link.dart` (link, silent token, unlink), `gmail_client.dart` (list + get over `http`, MIME walk, base64url, HTML-to-text), `gmail_sync.dart` (backfill 12 months newest first, catch-up from last sync − 1 day, cursor in secure storage, single-flight), `gmail_state.dart` (sealed: `NotLinked`, `Linked(email, lastSync)`, `Syncing(progress)`, `NeedsReconnect`, `Offline`), providers; `mobile/lib/features/onboarding/email_page.dart`; `mobile/lib/features/profile/email_section.dart`
- Modify: `auth_state.dart` (`OnboardingStep.email` after `banks`, both platforms), `onboarding_flow.dart`, `routes.dart`, `router.dart`, `import_lifecycle.dart` (start Gmail catch-up on open/resume), `settings_pages.dart` ("Your data" › Email), `platform_services.dart` (only if sharing `GoogleSignIn.instance.initialize`), `app_en.arb`, `site/privacy.html` (Gmail section + Limited Use statement with links), `docs/SECURITY.md`, `docs/GOOGLE_PLAY_COMPLIANCE.md`, `docs/ARCHITECTURE.md`, new `docs/GMAIL_SETUP.md` (owner steps for Testing mode, both platforms)
- Test: `mobile/test/app/gmail/*_test.dart`, `test/features/onboarding/email_page_test.dart`, `test/features/profile/email_section_test.dart`

**Interfaces:**
- Consumes: `ingestEmails`, `IncomingEmail`, `emailSenderQuery`, `watchUserEmailSenders`, `addEmailSender`, `removeEmailSender`, `deleteEmailOnlyTransactions` (Task 1).
- Produces: `gmailStateProvider`, `GmailSync.catchUp()`, `GmailLink.link()`, `GmailLink.unlink({required bool removeEmailOnly})`.
- Scope: `https://www.googleapis.com/auth/gmail.readonly`. Query: `from:(a OR b …) after:<unix seconds>`; split into several queries if the `q` string passes 1,500 chars. Page size 100; `messages.get?format=full`. Back off on 429 (1, 2, 4 s, then stop the run). Check the `google_sign_in` 7.x authorization API via Context7 before coding.

- [ ] **Step 1: Failing tests** (fake `http.Client`, fake authorizer): `link stores address and starts backfill`; `query contains bundled and user senders and after`; `long sender list splits queries`; `multipart picks text/plain`; `html-only body converted to text`; `backfill stops at 12 months`; `catch-up resumes from last sync minus a day`; `revoked token asks to reconnect`; `offline keeps state and retries next open`; `429 backs off then stops`; `unlink revokes, clears state and optionally removes email-only rows`; onboarding `link button shows disclosure then consent`, `not now advances`; settings `add sender validates address`, `remove sender`, `sync now`.
- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** **Step 4: Run** tests + analyze → PASS.
- [ ] **Step 5: Commit** `feat(app): link Gmail and read bank emails on the phone`.

### Task 8: Tappable charts

**Files:**
- Modify: `mobile/lib/features/insights/habits_page.dart` (`_Heatmap` cell tap), `premium/trends_page.dart` (bar tap), `insights/compare_widgets.dart` (`_DayCard`), `budgets/budgets_page.dart` (gauge and dot bar tap), `insights/insights_page.dart` (dot bars), `transactions/transactions_page.dart` (accept filters), `routes.dart` (`transactionsFiltered({DateTime? from, DateTime? to, String? category, int? weekday, int? band})` as query params), `router.dart`
- Test: one widget test per chart: `tap opens <target>`; transactions page `filters by weekday and band`, `filters by date range and category`.

**Interfaces:** Consumes `Routes.calendarOf` (Task 2).

- [ ] **Step 1: Failing tests. Step 2: Run → FAIL. Step 3: Implement** (wrap in `InkWell`/`GestureDetector` with `Semantics(button: true)`). **Step 4: Run → PASS. Step 5: Commit** `feat(app): every chart opens its detail`.

## Wave 3

### Task 9: Linked payments UI

**Files:**
- Create: `mobile/lib/features/linked/link_suggestion_card.dart`, `linked_group_page.dart`, `linked_providers.dart`
- Modify: `fincy_colors.dart` (`TxnColors.linked`: magenta, dark `#FF6FB5`, light `#C2307A`, check contrast), `txn_tile.dart` (`TxnKind.linked`), `transaction_row.dart` ("Linked?" chip for `groupStatus == suggested`; clubbed rows open the group page), `home_page.dart` and `insights_page.dart` (suggestion card when any), `routes.dart` (`linkedGroupOf(int id)`), `router.dart`, `app_en.arb`, `docs/UI_RULES.md`
- Test: `test/features/linked/*_test.dart`, row tests

**Interfaces:** Consumes Task 5 API.

- [ ] **Step 1: Failing tests.** `suggestion card lists members and net`; `Club calls clubGroup`; `Keep separate calls keepSeparate`; `clubbed row uses linked colour and shows net`; `zero net shows Settled`; `group page lists members and Unclub`; `suggested row shows Linked? chip`.
- [ ] **Step 2-5:** run → FAIL, implement, run → PASS, commit `feat(app): club linked payments`.

### Task 10: Docs, full suite, final review (controller)

- [ ] Update `docs/STATUS.md`, `docs/ARCHITECTURE.md` §2, `docs/REVIEW_CHECKLIST.md` and `docs/TESTING_CHECKLIST.md` (email and notification sources, linked groups), `docs/COMMON_FOOTSHOTS.md` for any trap hit.
- [ ] Run `npm run analyze` and `npm test` from the root → all green, 100% coverage.
- [ ] Final whole-branch review on Opus; fix wave; commit.
