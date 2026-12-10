# Email payment alerts in the background: design and plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A bank email raises the payment alert even when the app is closed. Banks send no SMS below ₹500, but they do send an email.

**Decision:** #159. It partly supersedes the "no background Gmail" rule (payment alerts spec, #144).

**Spec (short):**
- **Instant path:** while payment alerts are on and Gmail is linked, a notification posted by the Gmail app (`com.google.android.gm`) kicks the existing background read. Only the fact that Gmail posted is used. Its title and text are never read or kept.
  - Ruling: the Gmail notification shows the sender's display name, not the address, so matching "bank senders" on it is unreliable. The bank filter stays where it already is, in the Gmail query (`from:(bank senders)`).
- **Fallback path:** a periodic WorkManager job, about every 15 minutes, with a network constraint, runs the same read while alerts are on and Gmail is linked. It is cancelled when either turns off.
- **Background read:** the headless read and the live engine's `CatchUp.background()` add an incremental Gmail catch-up after SMS and notifications. It uses only `GmailAuthorizer.silentToken()`, never a screen. If there is no token, no mailbox match, or the quota stop is active, it skips quietly.
- **Unchanged:** parsing, dedup and reconciliation with SMS and app notifications (#103, #104, cross-channel email window 6 h), and the alert plan (IST-today, not handled, not notified).
- **Non-goals:** no backend and no push. Mail content is never sent anywhere (#103, #110).

**Base branch:** `feat/home-order-month-warning` (it holds the alerts fix). Work branches per task: `feat/ea-task1`, `feat/ea-task2`.

## Global Constraints

- **Coverage:** 100% line coverage on `mobile/lib` and the engine.
- **Native tests:** JVM unit tests for new Kotlin logic (`./gradlew :app:testDebugUnitTest`).
- **Privacy:** email text is never logged, stored outside the ledger, or sent anywhere (SECURITY.md Gmail section). The listener never reads Gmail notification extras.
- **Gating:** background Gmail runs only while payment alerts are on (switch on AND notifications granted, `AlertsSwitch.mayRead`) AND Gmail is linked. It never runs while signed out.
- **No UI in the background:** never `link()`, never prompt. `attemptLightweightAuthentication` is never used (SECURITY.md).
- **Pigeon:** contract changes are regenerated with the repo's script, and generated files are never hand-edited or formatted.
- **Agents:** run only their own tests, one process at a time. No emulator, device or app. No subagents.

## Review Focus

1. Revoked or expired Gmail consent in the background: the read skips without throwing, the SMS and notification part still completes, and alerts still sync.
2. Many Gmail notifications in a burst: one read with a follow-up round (`ReadAgain`), not a flood of reads.
3. Gmail unlinked, or alerts turned off: the periodic job is cancelled and the listener stops kicking for Gmail.
4. An email and an SMS for the same payment arrive in either order: one row, one alert.
5. A headless engine without an Activity: `silentToken()` works through the google_sign_in Android plugin, or the task reports it as BLOCKED with evidence.

---

### Task 1: Gmail in the background read (Dart)

**Files:**
- `mobile/lib/app/catch_up.dart` (`background()`, ~131-145)
- `mobile/lib/app/gmail/gmail_sync.dart`
- `mobile/lib/app/gmail/gmail_providers.dart`
- `mobile/lib/app/background_main.dart`
- Tests under `mobile/test/app/`.

- [ ] Verify from the google_sign_in Android plugin source in the pub cache whether `authorizationForScopes` or `silentToken` works with no Activity (headless FlutterEngine). Record the evidence in the report. If it cannot, stop and report BLOCKED.
- [ ] Failing tests for `background()`:
  - Gmail linked and alerts on: a new bank mail is ingested and alerted.
  - Gmail not linked: no Gmail call.
  - `silentToken` null: the SMS part still runs and alerts still sync.
  - Quota stop active: skipped.
- [ ] Implement an incremental Gmail catch-up in `background()`. Reuse the same catch-up the 15 s foreground poll uses (historyId check, then `after:` query). It runs under the same lease, and the `_leased` wrapper does the sync afterwards.
- [ ] Run the tests, then commit.

### Task 2: Gmail notification kick and periodic job (Kotlin + contract)

**Files:**
- `android/.../notify/FincyNotificationListener.kt`
- `notify/NotificationAllowlist.kt`, or a new wake-only set
- `background/Schedules.kt`
- `background/AlertsSwitch.kt`
- The Pigeon contract, and the Dart call site in `lib/features/alerts/payment_alerts.dart` (`applyNative`)
- JVM tests.

- [ ] Keep a wake-only package set `{com.google.android.gm}`, separate from the parsed allowlist, so its notifications are never queued or parsed. When one is posted and both the alerts flag and the Gmail-background flag are on, call `Schedules.kickRead`.
- [ ] Gmail-background flag: a host call, for example `setGmailBackground(bool)` (Pigeon), stored next to `fincy_alerts`. Dart sends `on && gmailLinked` from `applyNative`, and whenever the Gmail link changes.
- [ ] Periodic job: `PeriodicWorkRequest` for `ReadWorker`, 15 min, `NetworkType.CONNECTED`, unique name, KEEP. It is enqueued when the flag turns on and cancelled when it turns off or alerts turn off.
- [ ] JVM tests: wake-set gating, flag on/off enqueue/cancel, and alerts off cancels both. Dart tests for `applyNative` sending the flag.
- [ ] Commit.

### Task 3: Docs

- [ ] Update ARCHITECTURE (background read sources, the periodic job), SECURITY (Gmail background, silent token only), GOOGLE_PLAY_COMPLIANCE (the listener uses only the fact that Gmail posted; the Gmail restricted scope in the background) and TESTING_CHECKLIST (device check: a ₹1 UPI payment with email only gives an alert within seconds with Notification access on, within about 15 min without).
