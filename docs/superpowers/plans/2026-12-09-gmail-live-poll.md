# Gmail checked every 15 s while open: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A bank email (for example slice, which sends no SMS under ₹500) shows up within about 15–20 s while Fincy is open.

**Architecture:** While the app is resumed and the user is Ready with Gmail linked, a 15 s timer calls `GmailSync.poll()`. `poll()` makes one `users/me/profile` call and compares its `historyId` with the stored one; only a change (or no stored id) runs the existing incremental `catchUp()`, after which the id read before the run is stored. Open, resume and pull call `poll()` instead of the 2-minute gap.

**Tech Stack:** Flutter, Riverpod, `package:http` Gmail REST client.

**Decision:** #137 (owner, 2026-12-09). Builds on #134 (`docs/superpowers/specs/2026-12-09-live-inbox-fast-catchup-design.md`).

## Global Constraints

- Poll interval `gmailPollEvery = Duration(seconds: 15)`; only while the app is resumed, the user is `Ready`, and the state is `Linked` (not `NotLinked`, `GmailLoading`, `Syncing`, `NeedsReconnect`). `Offline` and `Unreachable` may poll (that is how they recover).
- A `GmailQuotaStop` from the profile call pauses polling for `gmailPollBackoff = Duration(minutes: 2)`. `GmailOffline` and other errors are swallowed; the next tick tries again. A poll never shows an error state by itself and never asks for sign-in (`silentToken()` null → return).
- The stored id: key-store key `gmail_history_id`, cleared with the rest in `GmailStore.clear()` and in `clearLastSync()` (rescan).
- The id is stored only after a `catchUp()` that finished its read (not cancelled, not failed), and it is the id read before that run, so mail that lands during the run is caught by the next tick.
- The profile check for the account (`opensMailbox`) is reused: one profile call per poll gives both the address and the `historyId`; a mailbox that is not the linked one never runs `catchUp()` from a poll.
- `gmailCatchUpEvery` and `catch_up_last_gmail` (#134) are removed; `CatchUp.auto()`, `now()` and `pull()` call `gmailSync.poll()` (unawaited, Ready only). The long pull still calls `rescan()`.
- 100% line coverage, `flutter analyze --fatal-infos` clean. No message text logged. No new dependency.

## Review Focus

1. A mail that arrives while a `catchUp()` from a poll is running is still picked up on the next tick (the stored id is the pre-run one).
2. App paused or user signed out: no timer keeps running (no polls in the background).
3. Quota stop: polls pause 2 minutes, then resume; no tight retry loop.
4. Unlink or account switch: the stored `historyId` is cleared, so the new account reads normally.
5. A poll during `Syncing` (backfill or long pull) does not start a second read.

### Task 1: Poll and timer

**Files:**
- Modify: `mobile/lib/app/gmail/gmail_client.dart` (`profile(token)` returning `({String? email, String? historyId})`; `opensMailbox` uses it)
- Modify: `mobile/lib/app/gmail/gmail_state.dart` (`GmailStore.historyId()`, `saveHistoryId(String)`, cleared in `clear()` and `clearLastSync()`)
- Modify: `mobile/lib/app/gmail/gmail_sync.dart` (`Future<void> poll()`, backoff, constants `gmailPollEvery`, `gmailPollBackoff`)
- Create: `mobile/lib/app/gmail/gmail_live.dart` (`GmailLive`: starts and stops the periodic timer; `gmailLiveProvider`)
- Modify: `mobile/lib/app/import_lifecycle.dart` (start on first frame and resume when Ready, stop on pause/inactive/hidden/detached and on leaving Ready, dispose)
- Modify: `mobile/lib/app/catch_up.dart` (use `poll()`; delete the 2-minute gate and its key)
- Test: `mobile/test/app/gmail/gmail_client_test.dart`, `gmail_sync_test.dart`, new `gmail_live_test.dart`, `mobile/test/app/catch_up_test.dart`; extend `test/support/gmail_fakes.dart` (`FakeGmail.historyId`, counted profile and list calls)

- [ ] **Step 1: Failing tests**
  - Client: `profile()` returns the address and `historyId`; a profile without them gives nulls.
  - Store: `saveHistoryId` / `historyId` round-trip; `clear()` and `clearLastSync()` remove it.
  - `poll()`: no stored id → one `catchUp()`, then the id is stored; same id → no list call; changed id → one `catchUp()` and the new id stored; mail added during that run (fake bumps `historyId` mid-run) → the next `poll()` runs again (Review Focus 1); `silentToken()` null → no call, state unchanged; another mailbox → no `catchUp()`; `NeedsReconnect`, `NotLinked`, `Syncing` → no call (Review Focus 5); `GmailQuotaStop` → no profile call for 2 minutes, then polls again (Review Focus 3); `GmailOffline` → swallowed, state unchanged; a cancelled or failed `catchUp()` stores no id.
  - `GmailLive` (fake async): resumed and Ready → a poll every 15 s; paused → no more polls; resumed → an immediate poll, then every 15 s; signing out → stops (Review Focus 2).
  - `CatchUp`: `auto()`, `now()` and `pull()` call `poll()` when Ready, never when Onboarding; no `catch_up_last_gmail` key is written; `pull()` never awaits it.
  - Unlink: the stored id is gone (Review Focus 4).
- [ ] **Step 2: Run** the named test files; they fail.
- [ ] **Step 3: Implement** to the constraints above.
- [ ] **Step 4: Run** `cd mobile && flutter test --coverage --timeout 60s`, `dart run tool/check_coverage.dart`, `flutter analyze --fatal-infos`; all pass. Commit `feat(gmail): check for new mail every 15 s while open, one profile call (#137)`.

### Task 2: Docs (controller)

`docs/ARCHITECTURE.md` (Gmail row and the #134 row: 15 s poll replaces the 2-minute gap), `docs/STATUS.md`, `docs/TESTING_CHECKLIST.md` (device check: a slice email appears within about 20 s while open). Then the full checks, install on the owner's phone, push, PR, merge after CI.
