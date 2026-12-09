# Live inbox while open, and fast catch-up: design

Date: 2026-12-09. Decision #134. Status: draft for owner approval.

## Why

New bank SMS should appear in Fincy without the user doing anything while the app is open, and opening the app or a short pull should bring in new SMS and Gmail payments quickly. Today a new SMS appears only on the next open, resume or pull, and each of those reclassifies the whole ledger and can wait up to 10 s for Gmail.

## Goals

- **Live:** a bank SMS that arrives while Fincy is in the foreground shows up as a row within about 1 s.
- **Nothing new is free:** open or resume with no new SMS does no engine work and no writes.
- **A few new SMS are quick:** open, resume or a short pull with up to 5 new SMS finishes the local work in under 1 s on the owner's phone (engine part under 20 ms on a 30,000-row ledger on the CI machine, from 196 ms today).
- **Gmail never holds the screen:** Gmail runs alongside, and its rows appear when written; the pull spinner does not wait for it.

## Non-goals

- No `RECEIVE_SMS`, background receiver, pending queue, WorkManager or headless engine (#134; later, with payment notifications).
- No change to the long pull (full re-read) or to iOS ingestion.

## Approaches considered

| Approach | Trade-off |
|---|---|
| **ContentObserver on `content://sms` while the activity is resumed (chosen, #134)** | Only `READ_SMS`, no Play declaration change, no OEM battery issues; works only while the app is open. |
| Dynamic `SMS_RECEIVED` receiver while open | Needs `RECEIVE_SMS` for no gain over the observer. |
| Full background design (#8) | Ledger ready before open, enables notifications; several times the work, needs `RECEIVE_SMS`, OEM device matrix. Deferred. |
| Poll the inbox every few seconds while open | Simple but wastes battery and still lags. |

## Design

### 1. Inbox watcher (Android)

- Kotlin `InboxWatcher`: a `ContentObserver` on `Telephony.Sms.CONTENT_URI`, registered in `MainActivity.onResume` and unregistered in `onPause`. Changes are debounced (400 ms, trailing) so one SMS that touches the store several times gives one signal.
- The signal goes to Dart through a new Pigeon `FlutterApi` method `onInboxChanged()`. It carries no message data. iOS gets the generated stub and never calls it.
- The same channel gets `onNotificationQueued()`, fired by the existing notification listener when it appends to its queue while the app is open, so allowlisted UPI-app notifications are also live.

### 2. Live path (Dart)

- `LiveInbox` listens to the two signals and calls `CatchUp.live(source)`: an SMS-only (or notification-only) incremental read. It is single-flight; a signal during a run marks one rerun at the end. It never starts Gmail, never shows a spinner, and skips while signed out, locked or before setup finishes.
- New rows arrive through the existing streams, so lists, totals and the money ripple update as they already do.

### 3. No-change fast path

- New Pigeon host method `inboxTop()` returns the highest inbox `_id` and its `date`: one indexed query, no message bodies, through the existing gate and permission handling.
- The engine keeps the received time of its high cursor next to `smsCatchupHigh`. If `inboxTop()` matches both, catch-up returns at once: no overlap probe, no gate push, no transaction, no classify. Otherwise it runs the existing catch-up, overlap probe included (#59 unchanged).

### 4. Two-tier classify (amended 2026-12-09, replaces "windowed classify")

An exact window cannot match a full classify: rides patterns are cross-payee over 183 days, linked groups chain 72 h gaps, a shared reference pairs transfers at any distance, and the new-payee rule counts all history. So:

- **Fast tier:** after an incremental ingest, `classifyIfDirty` classifies only the new rows, with the same per-row rules as the full pass: merchant, payee rule, user decisions, unsure, stored confirmed patterns, the payee's spend count, scan matches, and transfer pairing against existing rows (same amount within 30 min, or a shared reference). A newly paired older row is rewritten too, so totals are right at once. The ledger is settled as soon as this tier ends.
- **Full tier:** the existing full classify runs about 3 s after the last fast tier (coalesced) and corrects anything cross-row: patterns, linked groups, payee counts. It writes only changed rows, as today.
- The full classify still runs directly for first sync, rescans, the long pull, bundle or rule changes and settings changes.
- Correctness bar: for the common cases (merchant, rule, decision, unsure, transfer pair with an existing row, scan) the fast tier stores what a full classify would; after the full tier the ledger always equals a full classify.

### 5. Open, resume and short pull

- The 30 s minimum gap for SMS goes away (the no-change path makes repeats cheap); the 5 s double-start guard stays.
- Gmail catch-up on open and resume runs at most every 2 minutes (quota) and is never awaited by the pull. The short pull awaits SMS and notifications only; its 10 s cap stays as a safety net.
- The ledger hold for external runs (#131) is unchanged: Gmail holds totals only from its first written row to its end.

## Errors and edge cases

- Permission revoked while open: the observer may still fire; the read returns permission-denied and the existing revoked state shows. No crash, no retry loop.
- Many SMS at once (bank statement burst): debounce plus single-flight give one or two reads; windowed classify scales with the new rows.
- Inbox `_id` reuse or deletions: covered by the date check plus the existing overlap probe.
- A send, draft or OTP also fires the observer: the no-change path or the gate drops it cheaply.
- Activity paused mid-read: the read finishes; the observer is just unregistered.

## Testing

- Kotlin unit tests (JUnit) for `InboxWatcher` debounce and for `inboxTop()` on a fake source.
- Dart tests for `LiveInbox` (single-flight, rerun, auth gating), the no-change path, the pull not awaiting Gmail, and the Gmail 2-minute gap.
- Engine: fast-tier-equals-full tests for the common cases, and a benchmark: +5 rows on 30,000 under 20 ms, +1 row on 10,000 under 10 ms (fast tier).
- 100% coverage gates unchanged. On the owner's phone after install: SMS while open appears within about 1 s; open and short pull timings logged with temporary logs (not committed).

## Left to the builder

- Where `inboxTop()` lives in the Pigeon contract and the cursor date column name (engine schema change with migration and test).
