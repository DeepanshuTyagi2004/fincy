# Payment alerts, quick popups and Today's transactions: design

> Superseded in part by #159: background Gmail reading now exists (silent, incremental, wake by Gmail notification or a 15 min job); the "No background Gmail" lines below no longer hold.

**Date:** 2026-12-10 · **Status:** owner asked for autonomous mode, Claude's calls are marked · **Branch:** `feat/payment-notifications`
**Decisions:** #143 (payment notifications), #144 (background reading only while alerts are on; supersedes #134), #145 (#75 stays for in-app screens; notification flows are popups), #146 (Today's transactions on Home), #147 (Split this on Just paid cards).

## 1. Why

Fincy sees every payment, but today the user must open the app to sort or split one. The owner wants each payment to reach the user as it happens, as a quiet stacked notification with two quick actions, **Split** and **Change category**. Each action opens a small popup over whatever the user is doing, not the full app. Payments the user did not act on wait on Home under "Today's transactions". Anything still unsorted at the end of the day becomes a normal Just paid card the next day.

## 2. Goals, non-goals, anti-goals

**Goals**

- Each new spend payment of the day posts a notification within seconds of the bank SMS or payment-app notification, even when Fincy is closed (Android).
- Notifications stack as one group, collapsed to a one-line summary until expanded. Each payment row has Split and Change category.
- Split and Change open a popup over the current app (Android) with the same flows as in the app: the split form, and the compact category picker.
- Home shows "Today's transactions": a stacked deck of today's payments the user has not acted on, with Split, Change and Yes, and a Full view page like Just paid's.
- Just paid cards (Home and Full view) get "Split this".
- Background work runs only while payment alerts are on (#144).

**Non-goals**

- No background Gmail reading (needs network and a token refresh; Gmail still runs on open and every 15 s while open, #141).
- No iOS background reading: iOS ingestion (Shortcuts → App Intent) is not built. iOS gets the same notifications and actions once payments arrive, and the actions open the popup inside Fincy.
- No server push. Everything is local notifications.
- No change to how payments are classified.

**Anti-goals (a failure even if it works)**

- A notification for a payment that is not today's, not a spend, or already acted on.
- A notification that keeps showing after the user split or sorted the payment anywhere.
- An amount on the lock screen, or an amount shown when the user hides amounts.
- Two Dart engines ingesting at once, or a double-counted payment.
- Background work while alerts are off.
- A popup that changes data while app lock is on and the user has not unlocked.

## 3. Constraints

- `CODING_RULES.md`, `UI_RULES.md`, `SECURITY.md`, `GOOGLE_PLAY_COMPLIANCE.md`, `COMMON_FOOTSHOTS.md` in full: design tokens, `FincyCard`, l10n, light and dark, 320 dp and 200% text, reduced motion, 48 dp targets, screen-reader labels, 100% line coverage on app and engine, no message text stored or logged.
- "Today" is the IST calendar day (the engine's IST helpers).
- Tests run on the machine only: Dart unit and widget tests, Kotlin JVM unit tests, and the Pigeon `gen_contract --check`. No emulator or device.
- `RECEIVE_SMS` is a restricted permission. Fincy already plans the "SMS-based money management" declaration. The compliance doc must list it.

## 4. Approaches

**Background reading (Claude's call).**

1. *SMS broadcast plus WorkManager plus the existing catch-up* (chosen). An `SMS_RECEIVED` receiver (needs `RECEIVE_SMS`) applies the existing `IngestGate` to sender and body in memory and stores nothing. On a pass it enqueues one unique WorkManager job. The job runs the same incremental catch-up the app runs on resume: SMS from the cursor, then the payment-app notification queue. The SMS is read back from the system inbox, so no message text is ever queued by Fincy. This is simpler and more private than the planned encrypted `PendingQueue`, which this design drops.
2. *Content-URI-triggered job on `content://sms`* (READ_SMS only). It needs no new permission, but JobScheduler delays it in Doze and app-standby buckets, often by minutes. The owner wants alerts "as it happens". Rejected.
3. *Encrypted `PendingQueue` of message bodies* (the old ARCHITECTURE plan). It stores message text on the phone, against #6's spirit. The inbox already holds it. Rejected.

**Who runs the Dart work (Claude's call).** Only one engine ingests at a time:

- If the app's Flutter engine is alive (the process has a `MainActivity` engine, even when stopped), the worker asks it to read (a new `FincyEventsApi.readInBackground()`). That engine runs catch-up and the alert sync.
- Otherwise the worker starts a headless `FlutterEngine` on a new `fincyBackgroundMain` entrypoint, which does the same and then exits.
- A process-wide native `IngestLease` (a Kotlin singleton behind two new host calls) is held around every catch-up, in both engines, so the app's engine and a headless engine never overlap.

**The popup (Claude's call).**

1. *A translucent `PopupActivity` with its own Flutter engine* (chosen) on a new `fincyPopupMain` entrypoint, spawned from a shared `FlutterEngineGroup` so the second engine starts fast. It shows only the popup over the app underneath. It is excluded from recents, has its own task affinity, and closes when done. It needs no "draw over other apps" permission (#23 stays deferred).
2. *Native Kotlin dialogs.* Fast, but they duplicate the split and category UI outside Flutter, with no design tokens and no iOS. Rejected.
3. *Open MainActivity on a popup route.* This is an app redirect, which the owner ruled out. Kept only for iOS, where nothing else is possible.

**Posting notifications (Claude's call).** Native code posts through `NotificationCompat` and `UNUserNotificationCenter`, behind new Pigeon host calls. A plugin (`flutter_local_notifications`) was considered and rejected: its action taps cannot start a custom translucent activity, and the project already has a Pigeon contract.

## 5. Design

### 5.1 Engine (`fincy_engine`)

**Schema v12.** New table `payment_prompts (txn_id INTEGER PRIMARY KEY, notified_at INTEGER, handled_at INTEGER, handled_how TEXT)`. `handled_how` is `split`, `sorted`, `yes` or `later` (later is not handled, see below). Migration v11 → v12 with its test. `wipe()` clears it.

**Today's payments.** A payment is a *today payment* when its `ledgerClass` is `spend`, it is not `excluded`, it is not a clubbed linked-group member, and its `occurredAt` falls on today's IST date.

**New API on `FincyEngine`**

- `Stream<List<TodayPayment>> watchTodayPayments({DateTime Function()? now})`: today payments not handled, newest first, with snoozed ("Later") ones after the rest. `TodayPayment` carries the `LedgerEntry`, the category state (sorted by the user, sorted by a source, or unsorted with Fincy's guess and reason from the Just paid guess step), the `likely` chips (as in `CategoryQuestion`), the payee's `rulePattern`, and whether it was notified.
- `Future<List<TodayPayment>> alertsToPost()` and `Future<void> markNotified(List<int> txnIds)`.
- `Future<void> markHandled(int txnId, HandledHow how)` and `Future<void> clearHandled(int txnId)` (for Undo).
- `Future<void> snoozeToday(int txnId)` ("Later": moves it after the rest; it stays until the day ends).
- `void notifyExternalWrite()`: tells drift every table changed, so all streams re-read. It is used after another engine wrote.
- A user category decision (`setCategory`) or a rule (`upsertRule`) that sorts a today payment marks it handled `sorted` in the same transaction. Removing it (Undo) clears that handled mark.

**Just paid excludes today (#146).** `watchCategoryQuestions` drops payments whose `occurredAt` is on today's IST date. They join Just paid the next day. Streams re-emit at IST midnight: the app invalidates both providers on a timer set to the next IST midnight.

**DB opened by two engines.** `bootstrap` adds `PRAGMA journal_mode=WAL` and `PRAGMA busy_timeout=5000` to the setup, after the key. Ingest work is single-engine through the lease. The popup only writes small decisions.

### 5.2 Android native

- **Manifest:** `RECEIVE_SMS`. `SmsReceiver` (`SMS_RECEIVED`, `enabled="false"`). `PopupActivity` (translucent theme, `excludeFromRecents`, `taskAffinity=""`, `launchMode=singleTask`, `noHistory`). The WorkManager dependency `androidx.work:work-runtime-ktx`.
- **`SmsReceiver`:** reads the PDUs, applies `IngestGate` to sender and body in memory, keeps nothing, and on a pass calls `Schedules.kickRead()`. A failed gate does nothing.
- **`FincyNotificationListener`:** after `NotificationIntake` queues an item, it also calls `Schedules.kickRead()` when alerts are on.
- **`Schedules.kickRead()`:** an expedited unique one-time `ReadWorker` (`KEEP`, with a native "read again" flag the worker checks before it finishes, so a kick during a run is not lost). Out of quota, it runs as normal work. On API < 31 the expedited job needs `getForegroundInfo()`: a silent, low-importance "Checking new payments" notification on its own channel.
- **`ReadWorker`:** if the app engine is alive, it calls `FincyEventsApi.readInBackground()` and waits for `backgroundReadDone()` (timeout 60 s). Otherwise it starts a headless engine from the `FlutterEngineGroup` on `fincyBackgroundMain`, waits for `backgroundReadDone()` (60 s), and destroys it. It retries once on timeout.
- **`IngestLease`:** an in-process lock. Host calls `acquireIngestLease(timeoutMs) -> bool` and `releaseIngestLease()`.
- **Alerts switch on the native side:** `setPaymentAlerts(enabled)` enables or disables `SmsReceiver` (`setComponentEnabledSetting`) and stores the flag in a small native preference the listener reads. Off cancels the WorkManager job and every Fincy payment notification.
- **`PaymentAlertPoster`** (behind host calls `postPaymentAlerts(List<PaymentAlertMsg>)`, `cancelPaymentAlerts(List<int> txnIds)`, `cancelAllPaymentAlerts()`):
  - Channel "Payment alerts" (default importance, no heads-up after the first per group, `setOnlyAlertOnce`).
  - One notification per payment, id = txn id, group `payments-<IST date>`. A group summary (InboxStyle): "{n} payments today · ₹{total}", one line per payment. Collapsed it shows one line. Expanded it shows each payment.
  - A child: title "−₹389 · Raju Kirana", text "{Category} · 1:12 pm" or "Not sorted yet · 1:12 pm". Actions **Split** and **Change category**, each a `PendingIntent` to `PopupActivity` with the txn id and the action. A tap on the body opens the app at the payment's detail page (via the existing `consumeLaunchRoute`).
  - Sticky: `setOngoing(true)` and `setAutoCancel(false)`. On Android 14+ users can still swipe them away, which is accepted. A swipe changes nothing in Fincy: the payment stays on Home. Superseded by #169 and #170.
  - `setTimeoutAfter(ms until the next IST midnight)`, so the day's alerts clear themselves.
  - Lock screen: `VISIBILITY_PRIVATE` with a public version "New payment" and no amount. When the user hides amounts in Fincy, the amount is masked in the notification too.
  - Dart builds the message text (localised) and passes plain strings. Native code holds no logic beyond layout.
- **`PopupActivity`:** a `FlutterActivity` with transparent background mode, using an engine spawned from the group on `fincyPopupMain` with the txn id and action as entrypoint args. After a write it calls `ledgerChangedElsewhere()` for the app engine (if alive), which calls `engine.notifyExternalWrite()`. It finishes on close.

### 5.3 iOS native

- Implements the same host calls with `UNUserNotificationCenter`: thread identifier `payments-<IST date>`, a category with Split and Change category actions (`.foreground`), the same text and lock-screen rule. No timeout API exists, so the app removes yesterday's alerts on every open and every sync.
- An action tap stores a launch route (`fincy://popup/split/<id>` or `/change/<id>`). Dart shows the popup over the current screen when the app opens. A body tap opens the detail page.
- No `readInBackground` and no lease on iOS. Those host calls return false or no-op.

### 5.4 Dart: shared alert sync

`PaymentAlerts.sync()` (in a new `lib/features/alerts/`): reads `alertsToPost()`, posts the ones not yet notified, cancels the posted ones that are now handled or not today, rebuilds the summary, and calls `markNotified`. It runs:
- after every catch-up (resume, live signal, pull, background read),
- after every handled change (through a listener on `watchTodayPayments`),
- when the alerts switch changes.

It does nothing when alerts are off or the OS notification permission is denied.

**Entrypoints** (`lib/app/background_main.dart`, `lib/app/popup_main.dart`): both `@pragma('vm:entry-point')`. Both call `bootstrap()` with the same inputs as `main`, build a `ProviderContainer` with the same overrides (including `initialAuthStateProvider`), and do nothing unless the auth state is Ready.
- Background: acquire the lease, run the local catch-up (SMS and notification queue, not Gmail), `classifyIfDirty`, `PaymentAlerts.sync()`, release, then `backgroundReadDone()`.
- The app engine's `readInBackground()` does the same through `CatchUp`.
- Popup: shows `PaymentPopup` (below) on a transparent `MaterialApp` with the Fincy theme.

### 5.5 The popups (`PaymentPopup`)

A bottom-anchored `FincyCard` sheet over a dimmed scrim, max 85% of the screen height, with a drag handle and a close button. The top shows the payment: `TxnTile`, payee, "−₹389 · Today, 1:12 pm". The scrim and back button close it without changes.

- **App lock:** when app lock is on, the popup first asks for device authentication (`authenticatorProvider`). If that fails, it closes.
- **Split:** the body of `NewSplitPage` pulled into a reusable `SplitForm` (amount prefilled from the payment, note = payee, who picker with groups and people, Equally / Custom, Save). `NewSplitPage` uses the same widget, so there is one split flow. A 409 countdown shows inside the popup (the same 10 s count and ticket retry). A 402 limit shows the limit message with "See Premium", which opens the app at the paywall (the one place the popup opens the app). Signed out or offline: a message and "Open Fincy". On save: `markHandled(txnId, split)`, a check, then close.
- **Change category:** `CompactCategoryBack` as the popup body (search, likely chips with the guess or current category marked, New category, More, "Use for every {payee} payment"). It applies through the same code as Just paid answers (`upsertRule` / `setCategory`), which marks the payment handled. Then a check, then close. New category opens the editor inside the popup.
- After either, the posted notification is cancelled through `PaymentAlerts.sync()`.

### 5.6 Home: Today's transactions (`features/today/`)

- **Section** `TodaySection`, placed above `JustPaidSection`, hidden when empty and during the first read. `SectionHeader`: "Today's transactions", on the right "{n} · ₹{total}" and the "Full view" link to `/today`.
- **Deck:** the same `SwipeDeck` and linked-deck look as Just paid. Snapshot rules are as on Home Just paid (follows the live list).
- **Card front:** like `QuestionCard` front: `TxnTile`, payee, "{bank} · {method} · {time}", amount. The category block shows one of: the user's or a source's category ("Food · sorted by Fincy"), the guess ("Food?" with reason), or "What was it?". Pills: **Split**, **Change** and **✓ Yes**. Yes shows only for a guess or a source-sorted category ("Looks right").
  - Yes on a guess answers like Just paid, scope "every {payee} payment". Yes on a sorted payment marks it handled `yes`.
- **Swipe:** right = Yes (blocked with "Pick a category first" when there is nothing to confirm), left = Later (`snoozeToday`, to the back).
- **Change** flips to `CompactCategoryBack`, as in Just paid. **Split** opens `NewSplitPage` full screen (#75, #145) with the payment's amount, note and a new `txnId` in `SplitNewArgs`. Saving marks it handled `split`.
- **Tap on the card** opens `/today` (Full view) at that card.
- **Full view** `/today` (`TodayPage`): the Just paid Full view structure (top bar with close and progress, snapshot deck, `FullQuestionCard`-style front with hero, detail rows, original SMS, payee month), with the three pills and the full category back. Done state: "All caught up for today".
- **Undo** on every action (`showFincySnack`): `clearHandled`, plus `removeRule` / `clearCategory` where a category was set.

### 5.7 Just paid: Split this (#147)

- **Home compact card:** a Split pill joins Change and Yes. At 320 dp and 200% text the pills wrap under the guess block. Split is an icon pill (`call_split_rounded`, 48 dp target, label "Split this" for screen readers).
- **Full view card:** a labelled "Split" pill in the bottom row (three equal pills).
- It opens `NewSplitPage` with the shown payment. Splitting does not answer the category question, so the card stays.

### 5.8 Settings and permission

- A new "Payment alerts" switch on the Settings Notifications area (next to the existing "Payment notifications" source row; Claude's call: the different name avoids clashing with that row). Subtitle: "A notification for each payment, with Split and Change".
- Stored in the KeyStore as `payment_alerts`. It defaults to on when the OS notification permission is granted.
- Turning it on asks for the OS notification permission if needed and for `RECEIVE_SMS` (Android, same SMS group, when SMS consent exists), then calls `setPaymentAlerts(true)`. Turning it off calls `setPaymentAlerts(false)`, which disables the receiver, cancels work and clears the alerts.
- At app open the app re-applies the native state from the stored flag and the current OS permission. A revoked permission turns background work off.

### 5.9 Strings

"Payment alerts", "A notification for each payment, with Split and Change", channel name "Payment alerts", "Checking new payments", "{n} payments today · {amount}", "New payment", "Not sorted yet", "Split", "Change category", "Today's transactions", "{n} · {amount}", "{category} · sorted by Fincy", "Looks right", "All caught up for today", "Split this", "Open Fincy", "Sign in to split", "You're offline. Try again", "Unlock to continue", plus screen-reader labels for the popup close button and the pills.

## 6. Testing

- **Engine:** today-payment rules (spend only, IST day edges at 23:59 and 00:00, excluded, clubbed); handled via `setCategory`, rule, split, yes; Undo; snooze order; `alertsToPost` and `markNotified`; Just paid excludes today; v11 → v12 migration; `wipe`; WAL and busy timeout set in bootstrap.
- **Dart app:** `PaymentAlerts.sync` posts, cancels, skips when off or no permission (fake host); background entrypoint gated on Ready and the lease; Today section (hidden, header, pills, swipes, flip, Split route args, Undo); Today Full view; popup Split (save, countdown, limit, offline, signed out) and Change (always and once), app-lock gate; Just paid Split pill on both cards; the settings switch and the native calls; midnight invalidation; 320 dp, 200% text, light theme, long payee, big amount, hidden amounts.
- **Kotlin (JVM):** `SmsReceiver` gate pass and fail, nothing stored; `kickRead` uniqueness and the read-again flag; `IngestLease`; `PaymentAlertPoster` builds group, summary, actions, visibility, timeout and masked text (Robolectric is not in the project, so the builder logic is a pure function over a small notification model, tested on the JVM); the alerts switch toggles the component.
- `gen_contract --check` passes after the contract change.

## 7. Docs to update with the build

- `ARCHITECTURE.md`: §4 (receiver, worker, lease, poster, popup activity; drop `PendingQueue`), §5 contract calls, engine API and schema v12, the new entrypoints.
- `GOOGLE_PLAY_COMPLIANCE.md`: `RECEIVE_SMS` now used, receiver gated, nothing stored; notification content and lock-screen privacy.
- `SECURITY.md`: popup app-lock gate; notification privacy.
- `UI_RULES.md`: §4f Today's transactions and popups.
- `COMMON_FOOTSHOTS.md`: one ingesting engine at a time (lease); IST midnight for "today"; `notifyExternalWrite` after another engine writes.
- `REVIEW_CHECKLIST.md`, `TESTING_CHECKLIST.md`: alerts and popups area.
- `STATUS.md`.

## 8. Claude's calls (owner can override)

- SMS broadcast plus re-reading the inbox, not a queue of message bodies; the planned `PendingQueue` is dropped.
- Translucent Flutter popup activity, not native dialogs.
- "Today" is spend payments only; credits, transfers and card bills get no alert.
- Sticky as far as Android allows; swiping one away does not remove the payment from Home.
- Yes on Today's cards; swipe left is Later, as in Just paid.
- In-app Split stays full screen (#145); only notification actions use the popup.
- No background Gmail.
- The name "Payment alerts" for the switch.
- App lock gates the popup.
