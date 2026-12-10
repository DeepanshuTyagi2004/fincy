# Payment Alerts, Quick Popups and Today's Transactions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Post a stacked notification for each of today's spend payments (Android, read in the background), with Split and Change category actions that open a popup over the current app; show today's unhandled payments on Home as "Today's transactions"; add Split this to Just paid cards.

**Architecture:** The engine gains a `payment_prompts` table (schema v12) and a "today payments" stream, exposed as one-payment `CategoryQuestion`s so the existing Just paid widgets render them. Android adds an SMS receiver → WorkManager `ReadWorker` → either the live app engine or a headless engine runs the existing catch-up under a process-wide lease, then a shared Dart `PaymentAlerts.sync()` posts and clears native notifications through new Pigeon host calls. Notification actions start a translucent `PopupActivity` running a second Flutter entrypoint.

**Tech Stack:** Flutter/Dart, Riverpod, drift (SQLite3MultipleCiphers), Pigeon, Kotlin (WorkManager, NotificationCompat), Swift (UserNotifications).

**Spec:** `docs/superpowers/specs/2026-12-10-payment-alerts-design.md` (read it in full before your task). Decisions #143–#147 in `docs/DECISIONS.md`.

## Global Constraints

- Read `docs/CODING_RULES.md` and, for UI, `docs/UI_RULES.md` before writing code. Design tokens only in `lib/features` and `lib/widgets` (`test/app/no_raw_style_test.dart` enforces), every box a `FincyCard`, all text through l10n (`mobile/lib/l10n/app_en.arb`), light and dark, 320 dp width and 200% text, reduced motion, 48 dp touch targets, screen-reader labels.
- 100% line coverage on the app and on the engine (`tool/check_coverage.dart`).
- "Today" = the IST calendar day; use the engine's IST helpers, never `DateTime.now()` directly (inject `now`).
- No message text stored, logged or put in a Kotlin `data class`.
- Every snackbar through `showFincySnack`.
- Run only your own test files while working (owner rule); the controller runs the full `npm test` once at the end. Do not launch an emulator or device.
- Commit after each task with a Conventional Commit message ending in `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Test commands: engine `cd mobile/packages/fincy_engine && dart test <file>`; app `cd mobile && flutter test <file>`; Kotlin `cd mobile/android && ./gradlew :app:testDebugUnitTest --tests '<Class>'`; contract `cd mobile && dart run tool/gen_contract.dart` then `--check`.

## Review Focus

1. **IST midnight edges:** a payment at 23:59 IST is today until midnight and joins Just paid at 00:00; a payment at 00:01 UTC-shifted times is classified by IST, not device zone. Test in Task 1 and Task 2.
2. **An existing user rule auto-sorts a new payment:** it must still get a notification and a Today card (sorted by a user rule is not "handled"). Test in Task 1.
3. **Swiped-away notification on Android 14+:** must not be re-posted on the next sync (only never-notified payments are posted). Test in Task 4.
4. **Alerts off or OS permission revoked:** no post, no worker, receiver disabled, existing alerts cleared. Tests in Task 4, Task 6 and Task 13.
5. **App engine and headless engine at once:** the lease is held around every catch-up; a second acquirer waits or skips, never runs in parallel. Tests in Task 6 and Task 7.

---

### Task 1: Engine: payment prompts table and today payments

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/store/tables.dart`, `store/database.dart` (schemaVersion 12, migration `from < 12`), regenerate `database.g.dart` (`dart run build_runner build -d`), add the v12 schema dump under `test/drift` like v11.
- Create: `mobile/packages/fincy_engine/lib/src/classify/today_payments.dart`
- Modify: `mobile/packages/fincy_engine/lib/src/engine.dart`, `lib/fincy_engine.dart` (exports)
- Test: `mobile/packages/fincy_engine/test/today_payments_test.dart`, `test/migration_test.dart`

**Interfaces:**
- Produces:
  - Table `payment_prompts(txn_id INTEGER PK, notified_at INTEGER NULL, cleared_at INTEGER NULL, handled_at INTEGER NULL, handled_how TEXT NULL, snoozed_at INTEGER NULL)`; `wipe()` clears it.
  - `enum HandledHow { split, sorted, yes }`
  - `class TodayPayment { final CategoryQuestion question; final CategorySource source; final String category; final bool notified; final bool snoozed; LedgerEntry get entry => question.shown; bool get sorted => source != CategorySource.none; }` — `question` is a one-payment question: `key` = `'txn:<id>'`, `rulePattern` = the payee rule key (null with no payee), `txnIds` = `[id]`, `count` = 1, `totalPaise` = amount, `guess`/`guessReason`/`guessWord` from the existing guess step only when `source == none`, `likely` as in `CategoryQuestion` (with the current category first when sorted).
  - `Stream<List<TodayPayment>> watchTodayPayments({DateTime Function()? now})`: unhandled today payments, not snoozed newest first, then snoozed oldest snooze first.
  - `class AlertPlan { final List<TodayPayment> show; final List<int> newIds; final List<int> clear; }` and `Future<AlertPlan> alertPlan({DateTime Function()? now})`: `show` = the stream's list; `newIds` = ids in `show` with `notified_at` null; `clear` = ids with `notified_at` set, `cleared_at` null, and (handled or not today).
  - `Future<void> markNotified(List<int> txnIds)`, `Future<void> markCleared(List<int> txnIds)`, `Future<void> markHandled(int txnId, HandledHow how)`, `Future<void> clearHandled(int txnId)`, `Future<void> snoozeToday(int txnId)`.

- [ ] **Step 1: Write failing tests** in `today_payments_test.dart` (use the existing engine test fixtures/helpers in `test/category_questions_test.dart` as the pattern):
  - `only today spend payments` — spend at 10:00 IST today in; yesterday 23:59 IST out; credit, transfer, excluded, clubbed member out.
  - `IST day edges` — with `now` = today 00:00:30 IST, a payment at 23:59:59 IST yesterday is out and one at 00:00:10 IST is in.
  - `user rule sorted payment still listed` — a rule from before sorts today's payment: listed, `sorted == true`, `source == CategorySource.userRule`, `question.guess == null`.
  - `markHandled hides, clearHandled restores` (each `HandledHow`).
  - `snoozeToday moves to the back` — order: unsnoozed newest first, snoozed after.
  - `alertPlan` — new ids are the un-notified; after `markNotified` they leave `newIds`; after `markHandled` the id is in `clear`; after `markCleared` it leaves `clear`; a notified payment from yesterday is in `clear`.
  - In `migration_test.dart`: `v11 to v12 creates payment_prompts` and `wipe clears payment_prompts`.
- [ ] **Step 2:** Run `dart test test/today_payments_test.dart test/migration_test.dart` — expect FAIL (undefined names).
- [ ] **Step 3:** Implement the table, migration, `today_payments.dart` (pure building of `TodayPayment` from ledger rows + prompts, reusing `payeeKeyOf`, the guess step in `classify/guess.dart`, and the likely-chips logic from `category_questions.dart` — extract a shared helper there rather than copy it) and the engine methods. `watchTodayPayments` follows the same tables as `watchCategoryQuestions` plus `payment_prompts`.
- [ ] **Step 4:** Run the two test files — PASS. Run `dart analyze --fatal-infos`.
- [ ] **Step 5:** Commit `feat(engine): payment prompts table and today payments (schema v12)`.

### Task 2: Engine: handled marks from category writes, Just paid excludes today, external writes

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/engine.dart`, `lib/src/classify/category_questions.dart`
- Test: `mobile/packages/fincy_engine/test/today_payments_test.dart`, `test/category_questions_test.dart`

**Interfaces:**
- Consumes: Task 1 API.
- Produces:
  - `setCategory(int txnId, String category)` also marks `txnId` handled `sorted` in the same transaction; `clearCategory(int txnId)` also clears its handled mark.
  - `upsertRule(String pattern, String category, {int? handledTxnId})` and `removeRule(String pattern, {int? handledTxnId})`: mark / clear `handledTxnId` handled `sorted` in the same transaction.
  - `void notifyExternalWrite()`: marks every drift table updated so every `watch*` stream re-reads.
  - `watchCategoryQuestions` excludes payments whose `occurredAt` is on today's IST date.

- [ ] **Step 1: Failing tests:** `setCategory marks handled`, `clearCategory clears handled`, `upsertRule with handledTxnId marks only that payment`, `removeRule with handledTxnId clears it`, `notifyExternalWrite re-emits watchTodayPayments` (write through a second `FincyEngine` on the same in-memory/temporary DB file, then call `notifyExternalWrite` on the first and expect a new emission); in `category_questions_test.dart`: `today's payments are not questions` and `they become questions after IST midnight` (inject `now`).
- [ ] **Step 2:** Run both files — FAIL.
- [ ] **Step 3:** Implement. Existing callers of `upsertRule`/`removeRule` keep working (named param optional).
- [ ] **Step 4:** Run both files and the full `category_questions_test.dart` — PASS.
- [ ] **Step 5:** Commit `feat(engine): category writes mark today payments handled; Just paid skips today`.

### Task 3: Pigeon contract, bootstrap pragmas, native stubs

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart`; regenerate (`dart run tool/gen_contract.dart`) `lib/platform/contract.g.dart`, `android/.../contract/PlatformContract.g.kt`, `ios/Runner/PlatformContract.g.swift`
- Modify: `android/.../contract/ContractHost.kt` (stub new calls: lease and alerts delegated to new ports defaulting to no-ops), `ios/Runner/ContractHost.swift` (no-op stubs), test fakes of `FincyHostApi` under `mobile/test/support/`
- Modify: `mobile/lib/app/bootstrap.dart` (setup adds `PRAGMA journal_mode=WAL` and `PRAGMA busy_timeout=5000` after the key)
- Test: `mobile/test/app/bootstrap_test.dart` (or the existing bootstrap test file), `android/app/src/test/.../ContractHostTest.kt`

**Interfaces:**
- Produces (Pigeon, exact names):
  - `class PaymentAlertMsg { int txnId; String title; String body; String splitLabel; String changeLabel; }`
  - `class AlertBatchMsg { List<PaymentAlertMsg> alerts; String groupKey; String summaryTitle; List<String> summaryLines; String publicText; String channelName; int clearAtMillis; }`
  - HostApi additions: `void postPaymentAlerts(AlertBatchMsg batch)` (posts `alerts` as new children and (re)posts the summary), `void cancelPaymentAlerts(List<int> txnIds)`, `void cancelAllPaymentAlerts()`, `void setPaymentAlerts(bool enabled)`, `bool receiveSmsGranted()`, `@async bool acquireIngestLease(int timeoutMs)`, `void releaseIngestLease()`, `void backgroundReadDone()`, `void ledgerChangedElsewhere()`, `void closePopup()`.
  - FlutterApi `FincyEventsApi` additions: `void readInBackground()`, `void ledgerChanged()`.
  - Existing `requestSmsPermission()` now requests `READ_SMS` and `RECEIVE_SMS` together (Android).

- [ ] **Step 1: Failing tests:** `bootstrap sets WAL and busy timeout` (open a temp DB via `bootstrap`, assert `PRAGMA journal_mode` = `wal` and `PRAGMA busy_timeout` = 5000); Kotlin `ContractHostTest`: `lease and alert calls reach their ports`.
- [ ] **Step 2:** Run them — FAIL.
- [ ] **Step 3:** Edit the contract, regenerate, add stubs/ports (`AlertPort` and `LeasePort` interfaces in Kotlin with `None` defaults like `NotificationPort.None`), update Dart fakes so every existing test compiles.
- [ ] **Step 4:** Run `dart run tool/gen_contract.dart --check`, the two tests, and `flutter analyze --fatal-infos` — PASS.
- [ ] **Step 5:** Commit `feat(platform): contract for payment alerts, ingest lease and popup`.

### Task 4: Dart `PaymentAlerts` service and settings flag

**Files:**
- Create: `mobile/lib/features/alerts/payment_alerts.dart`, `mobile/lib/features/alerts/alert_text.dart`, `mobile/lib/features/alerts/alerts_providers.dart`
- Modify: `mobile/lib/l10n/app_en.arb` (alert strings from spec §5.9)
- Test: `mobile/test/features/alerts/payment_alerts_test.dart`, `alert_text_test.dart`

**Interfaces:**
- Consumes: Task 1–3.
- Produces:
  - `final paymentAlertsEnabledProvider` — `NotifierProvider<PaymentAlertsEnabled, bool>`; KeyStore key `payment_alerts`; default `true` when `notificationPermissionProvider` reports granted, else `false`; `Future<void> set(bool on)` stores and calls `host.setPaymentAlerts(on)` (off also `cancelAllPaymentAlerts()`).
  - `final paymentAlertsProvider = Provider<PaymentAlerts>`; `class PaymentAlerts { Future<void> sync(); }` — no-op when disabled or the OS permission is not granted; else `engine.alertPlan()` → `cancelPaymentAlerts(clear)` + `markCleared(clear)`; when `show` is non-empty, `postPaymentAlerts(batch)` with only `newIds` in `alerts` and every `show` payment in `summaryLines`, then `markNotified(newIds)`; when `show` is empty, also cancel the summary (via `cancelAllPaymentAlerts` only if nothing else is shown).
  - `AlertBatchMsg buildAlertBatch(AppLocalizations l10n, List<TodayPayment> show, Set<int> newIds, {required bool masked, required DateTime now})` in `alert_text.dart` — title `"−₹389 · Raju Kirana"` (masked amount when `maskAmountsProvider` is on), body `"{Category} · 1:12 pm"` or `"Not sorted yet · 1:12 pm"`, `summaryTitle` `"{n} payments today · ₹{total}"`, `publicText` `"New payment"`, `groupKey` `"payments-YYYY-MM-DD"` (IST), `clearAtMillis` = next IST midnight.

- [ ] **Step 1: Failing tests:** `buildAlertBatch` text and masking, group key and midnight; `sync posts only never-notified payments` (a notified payment that the user swiped away is not re-posted); `sync clears handled and yesterday's`; `sync does nothing when disabled`; `sync does nothing without OS permission`; `turning off cancels all and tells native`; `default follows permission`.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run — PASS.
- [ ] **Step 5:** Commit `feat(alerts): PaymentAlerts sync and the payment alerts flag`.

### Task 5: Android: notification poster

**Files:**
- Create: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertLayout.kt` (pure model), `alerts/AlertPoster.kt` (NotificationCompat + channel), `alerts/AlertActions.kt` (PendingIntent factory: `PopupActivity` with extras `txnId`, `action` = `split`|`change`; body tap = launch `MainActivity` with launch route `/txn/<id>` through the existing launch-route mechanism)
- Modify: `ContractHost.kt` (real `AlertPort`), `android/app/build.gradle.kts` (`androidx.core:core-ktx`), `res/values/strings.xml` if needed
- Test: `mobile/android/app/src/test/kotlin/com/fincy/fincy/AlertLayoutTest.kt`

**Interfaces:**
- Consumes: Task 3 `AlertBatchMsg`.
- Produces: `data class` is forbidden for text; use `class AlertSpec(...)` with fields `id: Int`, `title`, `body`, `group`, `ongoing = true`, `autoCancel = false`, `onlyAlertOnce = true`, `visibilityPrivate = true`, `publicTitle`, `timeoutAfterMs`, `actions: List<ActionSpec(label, action)>`; `fun layout(batch, nowMillis): AlertLayout(children: List<AlertSpec>, summary: AlertSpec)`. Channel id `payment_alerts`, importance default. Summary id `-1`, `setGroupSummary(true)`, InboxStyle lines.

- [ ] **Step 1: Failing tests** (`AlertLayoutTest`): children carry Split then Change actions with their txn id; summary is group summary with all lines; timeout = `clearAtMillis - now` (never negative); public version has no amount; ongoing and no auto-cancel.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement `AlertLayout` and the thin `AlertPoster` that maps it onto `NotificationCompat.Builder` and `NotificationManagerCompat` (checks `areNotificationsEnabled()`).
- [ ] **Step 4:** Run — PASS. `flutter build apk --config-only` not needed; `./gradlew :app:compileDebugKotlin` must pass.
- [ ] **Step 5:** Commit `feat(android): stacked payment alert notifications`.

### Task 6: Android: background reading

**Files:**
- Create: `kotlin/.../background/SmsReceiver.kt`, `background/Schedules.kt`, `background/ReadWorker.kt`, `background/IngestLease.kt`, `background/EngineHub.kt` (owns the `FlutterEngineGroup`, `appEngine` registration, `spawnHeadless()`), `background/AlertsSwitch.kt` (component toggle + native pref), `FincyApplication.kt`
- Modify: `AndroidManifest.xml` (`RECEIVE_SMS`; `android:name=".FincyApplication"`; `SmsReceiver` with `SMS_RECEIVED` filter, `enabled="false"`, `exported="true"`, `android:permission="android.permission.BROADCAST_SMS"`), `MainActivity.kt` (register/unregister the app engine with `EngineHub`; move host wiring into a reusable `ContractWiring.attach(context, engine)`), `notify/FincyNotificationListener.kt` (kick when `AlertsSwitch.isOn`), `ContractHost.kt` (real `LeasePort`, `setPaymentAlerts`, `receiveSmsGranted`, `backgroundReadDone`), `permission/` (request both SMS permissions), `build.gradle.kts` (`androidx.work:work-runtime-ktx`)
- Test: `android/app/src/test/.../IngestLeaseTest.kt`, `SmsReceiverGateTest.kt`, `SchedulesTest.kt`, `AlertsSwitchTest.kt`

**Interfaces:**
- Consumes: Task 3 contract.
- Produces:
  - `object IngestLease { fun tryAcquire(timeoutMs: Long): Boolean; fun release() }` (in-process, fair, re-entrant-safe: a second acquire blocks up to timeout then returns false).
  - `object Schedules { fun kickRead(context) }` — unique work `fincy-read`, `ExistingWorkPolicy.KEEP`, expedited with `RUN_AS_NON_EXPEDITED_WORK_REQUEST`; sets `ReadAgain` flag when work is already enqueued/running.
  - `ReadWorker` (CoroutineWorker): loop { clear ReadAgain; if `EngineHub.appEngine != null` → `FincyEventsApi.readInBackground()` else spawn headless on `fincyBackgroundMain`; await `backgroundReadDone` (60 s) } while ReadAgain; destroy the headless engine; `getForegroundInfo()` returns a silent notification on channel `background_read` ("Checking new payments").
  - `SmsReceiver.onReceive`: gate sender+body in memory with `IngestGate` (pure function `shouldKick(sender, body, gate): Boolean` for tests); on pass and `AlertsSwitch.isOn` → `kickRead`. Never stores the body.
  - `AlertsSwitch.set(context, on)`: `setComponentEnabledSetting` for `SmsReceiver`, stores the flag; off → `WorkManager.cancelUniqueWork("fincy-read")`.

- [ ] **Step 1: Failing tests:** lease exclusive + timeout + release; `shouldKick` true for a bank sender with ₹ amount, false for phone-number sender, OTP body, closed gate; `kickRead` while running sets ReadAgain (with WorkManager test helpers `work-testing`); `AlertsSwitch` off cancels work and disables the component (fake `ComponentToggler` interface).
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the four test classes and `./gradlew :app:compileDebugKotlin` — PASS.
- [ ] **Step 5:** Commit `feat(android): background SMS reading through WorkManager and a single ingest lease`.

### Task 7: Dart entrypoints: background read and external-write refresh

**Files:**
- Create: `mobile/lib/app/background_main.dart` (`@pragma('vm:entry-point') Future<void> fincyBackgroundMain()`), `mobile/lib/app/engine_container.dart` (shared `Future<ProviderContainer?> openContainer({required overrides})` used by `startApp`, background and popup)
- Modify: `mobile/lib/app/app.dart` (use `openContainer`), `mobile/lib/app/catch_up.dart` (wrap each catch-up in `acquireIngestLease(15000)` / `releaseIngestLease()`; after any catch-up call `paymentAlertsProvider.sync()`; new `Future<void> background()` = local read (SMS + notification queue, no Gmail) + `classifyIfDirty` + alerts sync), `mobile/lib/app/import_lifecycle.dart` (handle `FincyEventsApi.readInBackground` → `catchUp.background()` then `host.backgroundReadDone()`; `ledgerChanged` → `engine.notifyExternalWrite()`; resume runs `PaymentAlerts.sync()`)
- Test: `mobile/test/app/background_main_test.dart`, `mobile/test/app/catch_up_test.dart` (existing file: add cases)

**Interfaces:**
- Consumes: Tasks 2–4.
- Produces: `Future<void> runBackgroundRead(ProviderContainer c)` (testable body of the entrypoint): returns early (still calling `backgroundReadDone`) unless auth is Ready; otherwise `catchUp.background()`; always `backgroundReadDone()` in `finally`.

- [ ] **Step 1: Failing tests:** `background read does nothing when not Ready` (but reports done); `background read runs local catch-up and alerts sync, not Gmail`; `catch-up skips when the lease is not acquired` (fake host returns false) and `always releases`; `readInBackground event runs background and reports done`; `ledgerChanged calls notifyExternalWrite`.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run — PASS.
- [ ] **Step 5:** Commit `feat(app): background read entrypoint and alert sync after every catch-up`.

### Task 8: Reusable `SplitForm` and split handled marks

**Files:**
- Create: `mobile/lib/features/splits/split_form.dart`
- Modify: `mobile/lib/features/splits/new_split_page.dart` (page = scaffold + `SplitForm`), `SplitNewArgs` gains `final int? txnId;`, `mobile/lib/features/transaction/transaction_page.dart` (`_startSplit` passes `txnId: entry.id`)
- Test: existing split page tests (find with `grep -rl NewSplitPage mobile/test`), new `mobile/test/features/splits/split_form_test.dart`

**Interfaces:**
- Produces: `class SplitForm extends ConsumerStatefulWidget { const SplitForm({required SplitNewArgs args, required void Function(SplitResult) onDone, SplitFormHost host = SplitFormHost.page}); }` where `enum SplitResult { saved, savedLocal, cancelled }` and `SplitFormHost { page, popup }`. In `page` mode the countdown (409) and limit (402) push `Routes.splitWait` / `Routes.splitLimit` as today; in `popup` mode the countdown runs inline in the form (same 10 s, then ticket retry) and the limit shows the limit text with a "See Premium" button that calls `onOpenApp(Routes.paywall)` (constructor param `ValueChanged<String>? onOpenApp`). On a save with `args.txnId != null` it calls `engine.markHandled(txnId, HandledHow.split)`.

- [ ] **Step 1: Failing tests:** page behaviour unchanged (existing tests stay green); `save with txnId marks handled split`; `popup countdown runs inline then retries with ticket`; `popup limit shows See Premium and calls onOpenApp`; `offline shows error and keeps form`.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Extract and implement.
- [ ] **Step 4:** Run split tests — PASS.
- [ ] **Step 5:** Commit `refactor(splits): SplitForm shared by the page and the popup`.

### Task 9: Payment popup (Flutter), popup entrypoint, Android `PopupActivity`, iOS in-app popup

**Files:**
- Create: `mobile/lib/features/alerts/payment_popup.dart`, `mobile/lib/app/popup_main.dart` (`@pragma('vm:entry-point') Future<void> fincyPopupMain(List<String> args)`; args `[txnId, action]`), `android/.../popup/PopupActivity.kt`, `res/values/styles.xml` translucent theme `Theme.Fincy.Popup`
- Modify: `AndroidManifest.xml` (`PopupActivity`: `theme=@style/Theme.Fincy.Popup`, `excludeFromRecents="true"`, `taskAffinity=""`, `launchMode="singleTask"`, `noHistory="true"`, `exported="false"`), `mobile/lib/app/router.dart` / launch-route handling so `fincy://popup/split/<id>` and `/change/<id>` (iOS) show `PaymentPopup` over the current route via `showFincyBottomSheet`-style modal
- Test: `mobile/test/features/alerts/payment_popup_test.dart`, `mobile/test/app/popup_main_test.dart`

**Interfaces:**
- Consumes: Tasks 1, 2, 7 (`openContainer`), 8 (`SplitForm`), `CompactCategoryBack`, `answerQuestion` logic.
- Produces: `enum PopupAction { split, change }`; `class PaymentPopup extends ConsumerWidget { const PaymentPopup({required int txnId, required PopupAction action, required VoidCallback onClose, ValueChanged<String>? onOpenApp}); }`. It loads the payment from `watchTodayPayments` (falls back to the ledger entry when it is no longer today). App lock on → `authenticatorProvider` first; failure → `onClose`. Change uses `CompactCategoryBack` with the payment's `question`; an answer calls `setCategory` or `upsertRule(..., handledTxnId:)`; then `PaymentAlerts.sync()`, `host.ledgerChangedElsewhere()`, a check mark (`Motion` token duration; none under reduced motion), `onClose`. Split uses `SplitForm(host: SplitFormHost.popup)`. In `fincyPopupMain`, `onClose` = `host.closePopup()` (Kotlin finishes the activity), `onOpenApp(route)` launches `MainActivity` with that route then closes.

- [ ] **Step 1: Failing tests:** popup shows payee, amount, time; Change "every payment" calls `upsertRule` with `handledTxnId`, "just this" calls `setCategory`; after answer: sync, `ledgerChangedElsewhere`, `onClose`; Split saves through `SplitForm` and closes; app lock failure closes without writing; scrim tap / back closes without writing; signed-out shows "Sign in to split" + "Open Fincy"; 320 dp, 200% text, light theme; `fincyPopupMain` body (`runPopup(container, args)`) parses args and rejects bad ones by closing.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement Dart, then `PopupActivity` (`FlutterActivity`, `getRenderMode() = texture`, `getTransparencyMode() = transparent`, engine from `EngineHub.group.createAndRunEngine(context, DartEntrypoint(..., "fincyPopupMain"), args)`, `ContractWiring.attach`, `closePopup` → `finish()`).
- [ ] **Step 4:** Run the Dart tests and `./gradlew :app:compileDebugKotlin` — PASS.
- [ ] **Step 5:** Commit `feat(alerts): Split and Change popups from payment notifications`.

### Task 10: iOS notifications

**Files:**
- Create: `mobile/ios/Runner/PaymentAlerts.swift`
- Modify: `mobile/ios/Runner/ContractHost.swift` (real `postPaymentAlerts`, `cancelPaymentAlerts`, `cancelAllPaymentAlerts`, `setPaymentAlerts`; `receiveSmsGranted` false; lease true/no-op; `backgroundReadDone`/`ledgerChangedElsewhere`/`closePopup` no-op), `AppDelegate.swift` (`UNUserNotificationCenterDelegate`; action `split`/`change` → stores launch route `fincy://popup/<action>/<id>`; body tap → `/txn/<id>`; foreground presentation `.banner, .list`)

**Interfaces:**
- Consumes: Task 3 contract, the existing `consumeLaunchRoute`.
- Produces: category id `payment`, actions `split` and `change` with `.foreground`; `threadIdentifier` = `groupKey`; request id = `"pay-<txnId>"`; `hiddenPreviewsBodyPlaceholder` = `publicText`; on `postPaymentAlerts` also removes delivered requests whose thread id is not `groupKey` (yesterday's).

- [ ] **Step 1:** No Swift unit tests exist in the project; the Dart side of the launch route is tested in Task 9. Write the code.
- [ ] **Step 2:** Verify with `cd mobile && flutter build ios --debug --no-codesign` if Xcode is installed; otherwise state in the report that the Swift was not compiled.
- [ ] **Step 3:** Commit `feat(ios): payment alerts through UserNotifications`.

### Task 11 (after Task 12): Home "Today's transactions" and its Full view

**Files:**
- Create: `mobile/lib/features/today/today_providers.dart`, `today_section.dart`, `today_page.dart`, `answer_today.dart`
- Modify: `mobile/lib/features/home/home_page.dart` (insert `TodaySection` before `JustPaidSection`), `mobile/lib/app/routes.dart` (`static const today = '/today'`), `router.dart`, `mobile/lib/features/sorting/question_parts.dart` (`GuessBlock` gains `String? sortedCategory` → shows "{Category} · sorted by Fincy" / by you; `AnswerPills` Yes label "Looks right" when sorted), `question_card.dart` / `full_question_card.dart` (optional `sortedCategory`, pass-through)
- Test: `mobile/test/features/today/today_section_test.dart`, `today_page_test.dart`

**Interfaces:**
- Consumes: Task 1 `TodayPayment`, Task 2, Task 8 `SplitNewArgs.txnId`, Task 12 `onSplit`.
- Produces:
  - `final todayRolloverProvider` — invalidates `categoryQuestionsProvider` and `todayPaymentsProvider` at the next IST midnight via a `Timer` (cancelled on dispose); watched by `HomePage` so it lives while Home does.
  - `final todayPaymentsProvider` — stream over `watchTodayPayments()`, waits for `untilSettled(ref)`, empty during the first read (same pattern as `categoryQuestionsProvider` in `sorting_providers.dart`).
  - `Future<bool> answerToday(WidgetRef ref, ScaffoldMessengerState m, TodayPayment p, {String? category, bool always = true, bool yes = false})` — `yes` on a sorted payment → `markHandled(id, yes)`; a category → `upsertRule(rulePattern, category, handledTxnId: id)` when `always && rulePattern != null`, else `setCategory(id, category)`; snackbar with Undo (`clearHandled` + `removeRule(..., handledTxnId:)` / `clearCategory`). Same live-question guard as `answerQuestion`.
  - `TodaySection`: header "Today's transactions", right "{n} · {amount}" + Full view link; `SwipeDeck` of `QuestionCard(question: p.question, sortedCategory: ..., onSplit: ...)`; right swipe = Yes (blocked with "Pick a category first" when unsorted with no guess), left = `snoozeToday`; card tap → `context.push(Routes.today, extra: p.entry.id)`.
  - `TodayPage`: snapshot deck like `JustPaidPage` starting at the tapped id; `FullQuestionCard` with Split; done state "All caught up for today" + "Back to Home".

- [ ] **Step 1: Failing tests:** section hidden when empty and during first read; header count and total (masked when amounts are hidden); Yes on a guess → rule with `handledTxnId`; Yes on sorted → `markHandled(yes)`; swipe left → `snoozeToday`; blocked right swipe; Change flips and answers; Split pushes `Routes.splitNew` with `txnId`; Undo for each; tap opens `/today` at that card; Full view progress and done state; Home order (Today before Just paid); rollover at IST midnight moves an unsorted card from Today to Just paid (fake async); 320 dp, 200% text, light theme, long payee, ₹99,99,99,999.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the two files plus `test/features/sorting/` and `test/features/home_test.dart` — PASS.
- [ ] **Step 5:** Commit `feat(today): Today's transactions on Home and its Full view`.

### Task 12: Just paid cards: Split this

**Files:**
- Modify: `mobile/lib/features/sorting/question_parts.dart` (`AnswerPills` gains `VoidCallback? onSplit`: compact = icon pill `Icons.call_split_rounded` with semantics label "Split this"; large = labelled "Split" pill, three equal widths; at narrow width / large text the pills wrap below the guess block), `question_card.dart`, `full_question_card.dart` (pass `onSplit`), `just_paid_section.dart`, `just_paid_page.dart` (`onSplit` → `context.push(Routes.splitNew, extra: SplitNewArgs(paise: e.amount.value, note: e.payeeLabelText(l10n), txnId: e.id))`)
- Test: `mobile/test/features/sorting/just_paid_section_test.dart`, `just_paid_page_test.dart`

**Interfaces:**
- Produces: `AnswerPills({required bool hasGuess, required VoidCallback onChange, required VoidCallback onYes, VoidCallback? onSplit, bool large = false})`.

- [ ] **Step 1: Failing tests:** Home card shows a Split pill with label "Split this" for screen readers; tapping it pushes `/split/new` with the shown payment's amount, payee note and txn id; the card stays (question not answered); Full view shows three equal pills; 320 dp + 200% text: no overflow, pills wrap.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `test/features/sorting/` — PASS.
- [ ] **Step 5:** Commit `feat(sorting): Split this on Just paid cards`.

### Task 13: Settings switch and permissions

**Files:**
- Modify: `mobile/lib/features/profile/settings_pages.dart` (a "Payment alerts" `Switch` row with subtitle "A notification for each payment, with Split and Change", in the same group as the "Payment notifications" row), `mobile/lib/app/app.dart` or `import_lifecycle.dart` (on open and resume: re-apply `host.setPaymentAlerts(enabled && osPermission && (iOS || receiveSmsGranted))`)
- Test: `mobile/test/features/profile/payment_alerts_switch_test.dart`

**Interfaces:**
- Consumes: Task 4 `paymentAlertsEnabledProvider`, `notificationPermissionProvider`, `host.requestSmsPermission`, `host.receiveSmsGranted`.
- Produces: turning on → request OS notification permission if not granted (denied → switch stays off with a snackbar "Allow notifications in Settings" + action opening app settings); Android with SMS consent and no `RECEIVE_SMS` → `requestSmsPermission()`; then `set(true)` and `PaymentAlerts.sync()`. Turning off → `set(false)`.

- [ ] **Step 1: Failing tests:** switch reflects the flag; on with permission granted calls `setPaymentAlerts(true)` and sync; on with permission denied stays off and shows the snackbar; Android requests SMS when `receiveSmsGranted` is false; off calls `setPaymentAlerts(false)` and `cancelAllPaymentAlerts`; resume re-applies false when the OS permission was revoked.
- [ ] **Step 2:** Run — FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run — PASS.
- [ ] **Step 5:** Commit `feat(settings): payment alerts switch`.

### Task 14: Docs

**Files:** `docs/ARCHITECTURE.md` (§2 current state, §4 receiver/worker/lease/poster/popup, drop `PendingQueue`, §5 new contract calls, engine API and schema v12, the two entrypoints), `docs/GOOGLE_PLAY_COMPLIANCE.md` (`RECEIVE_SMS` now requested with `READ_SMS`; receiver gated in memory, nothing stored; notification lock-screen privacy; merged-manifest list), `docs/SECURITY.md` (popup app-lock gate; notification privacy), `docs/UI_RULES.md` (§4f Today's transactions, popups, Split pill), `docs/COMMON_FOOTSHOTS.md` (one ingesting engine at a time; IST midnight for "today"; `notifyExternalWrite` after another engine writes; never re-post a notified payment), `docs/REVIEW_CHECKLIST.md`, `docs/TESTING_CHECKLIST.md` (alerts and popups area), `docs/STATUS.md`.

- [ ] **Step 1:** Update each doc, short and factual.
- [ ] **Step 2:** Commit `docs: payment alerts, popups and Today's transactions`.
