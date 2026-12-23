# Fincy — Testing Checklist

The testing rules (feature-level tests, 100% coverage, no test bloat, unit and integration tests only) are in `CODING_RULES.md` §4. This list says *what* to cover.

Features are tested with unit and integration tests only. Nobody launches an emulator, simulator or device to test a feature. The device checks at the end are run before every release, not as part of feature work.

## Before every PR
- [ ] `flutter analyze --fatal-infos` (app) and `dart analyze --fatal-infos` (`packages/fincy_engine`) report no issues.
- [ ] `flutter test` and `dart test` (engine) pass, including both architecture tests and the lifecycle registry test.
- [ ] Backend `npm run typecheck` and `npm test` pass (in `backend/`).
- [ ] Engine coverage gate passes: `dart run coverage:test_with_coverage` then `dart run tool/check_coverage.dart` (in `packages/fincy_engine`). Generated Drift code is current: `dart run build_runner build --delete-conflicting-outputs` leaves no `git diff`.
- [ ] Coverage is 100% for the app, the engine and the backend (generated and native code excluded, `CODING_RULES.md` §4). App: `flutter test --coverage` then `dart run tool/check_coverage.dart` (in `mobile/`); exclusions and reasons are listed in `_excluded` there.
- [ ] `dart run tool/gen_contract.dart --check` passes (in `mobile/`) and the Gradle unit tests pass: `./gradlew :app:testDebugUnitTest` (in `mobile/android/`, Java 17).

## Parsing (unit tests, pure Dart)
For each supported bank or provider template:
- [ ] Debit, credit, UPI sent, UPI received, IMPS, NEFT, RTGS, ATM, card.
- [ ] Refund, reversal, failed, pending.
- [ ] Amount formats: `Rs.1,234.50`, `INR 1234.5`, `Rs 1,00,000`, `₹1234`, no decimals.
- [ ] Masked accounts: `XX1234`, `*1234`, `A/c ...1234`.
- [ ] Date formats: `07-11-26`, `07Nov26`, `07/11/2026`, `2026-11-07 18:49`, and missing dates (fall back to SMS timestamp).
- [ ] Missing merchant. Multiple amounts in one message (transaction amount vs. balance).
- [ ] Negative cases that must **not** become transactions: OTP, promo with an amount, balance-only, payment reminders, offers, loan ads.
- [ ] Unknown format goes to "unknown" and is recorded, not dropped or misparsed.
- [ ] Fixtures are synthetic only. No real personal SMS.
- [ ] A debit alert ending "never share your OTP" is a transaction. A real OTP is `NonFinancial`.
- [ ] Non-financial messages (OTP, promo, reminder, offer, loan ad, balance-only) leave no row in any table.
- [ ] Unknown direction becomes `NeedsReview` with its amount. `ResolveDirection` then moves it into totals.
- [ ] Gate parity: the same credential-shape fixtures give the same verdict in Dart and Kotlin.
- [ ] A template changed without a `rev` bump is quarantined by the bundle guard.
- [ ] `Parser.parse` never throws (fuzz).
- [ ] A new bank wording (a bank says "deposited", "Cr", "purchase"...): add a fixture to `test/fixtures/sms_corpus.json` first (fake names and accounts, the real shape), see it fail, then extend the bundle vocabulary or a template. Keep the negatives (OTP, promo, reminder, not completed, balance only) green; `test/sms_corpus_test.dart` reports the pass rate.

## Reconciliation and deduplication
- [ ] The same transaction via SMS and notification produces one transaction with two source events.
- [ ] A duplicate SMS (re-delivered) produces one transaction.
- [ ] Two real transactions with the same amount a minute apart stay two transactions.
- [ ] A refund links to the original. A reversal cancels the original.
- [ ] A failed payment followed by a successful retry counts once.
- [ ] Pending, then confirmed, updates one transaction.
- [ ] Out-of-order and late-arriving events are handled.
- [ ] Permutation invariance (property test): any arrival order of the same events gives the same transactions.
- [ ] Idempotence: reconciling twice gives a no-op plan. Replay after a crash between commit and ack changes nothing.
- [ ] A refund processed before its purchase (newest-first scan) links when the purchase arrives.
- [ ] Notification updated in place, and notification key reused across two payments: two transactions, not one.
- [ ] An unknown-direction event sharing a UTR with a debit and a credit stays alone (`ambiguousStrongMatch`).
- [ ] A poison event is dead-lettered after 3 faults while the others are processed. Five faults with no success stop the run.

## Statement import (engine tests)
- [ ] A statement row matches a ledger row of the same amount and direction on the same or an adjacent IST day; matching is one to one.
- [ ] A row whose only candidate is taken makes the row that took it move to another candidate; nothing is added while a chain of moves can match both.
- [ ] A UTR match wins over a closer date; a ledger row without an account on the same bank matches.
- [ ] Added rows are `statement` payments with their balance, counted in the month; a re-import adds nothing.
- [ ] An added missed credit closes the balance gap and sits after the same-day row it follows.

## Classification
- [ ] Each priority level (rules, merchant, UPI mapping, user history, ...) is tested in isolation.
- [ ] A user correction overrides everything and persists.
- [ ] P2P recipients move from ask, to suggest, to auto only after the threshold is met.
- [ ] Provenance is recorded for each classification.

## Privacy and security
- [ ] Tests assert that log calls, analytics events and sync payloads carry no SMS text, OTPs or full account numbers.
- [ ] A backend test asserts that no sync endpoint accepts a field that could carry raw message text.
- [ ] Data export contains the user's data. Delete removes it locally and on the backend.
- [ ] Consent revocation stops ingestion immediately.

## History import, encryption and disclosure
- [ ] A reused inbox id (deleted newest message, new date) is ingested once; the overlap probe adds no duplicates, and repeated catch-ups with no new SMS give all-zero counts and leave `ingest_stats` unchanged; the same id and date is still a duplicate; the high mark never moves down.
- [ ] A key store read that throws is retried (200 ms, 400 ms), then shows the startup error with Try again and Start fresh; nothing is written or moved until Start fresh is confirmed, Cancel does nothing, and buttons are disabled while a retry runs (with a spinner unless reduced motion is on).
- [ ] A missing or corrupt key starts a fresh ledger and keeps other secure entries; `excludeFromBackup` is called for the ledger and its existing side files, and its failure does not block launch.
- [ ] Home shows the failed-import banner only when the ledger has rows, and it disappears while a retry runs (320 dp, text scale 2.0, both themes).
- [ ] Backfill imports newest first, stops at the first failure and resumes from the saved cursor; catch-up picks up only newer messages; re-import creates no duplicates.
- [ ] A permission-denied or revoked state shows the permission-missing UI; any other platform error is recoverable and retried.
- [ ] The SMS disclosure screen shows before the system permission prompt, and declining leaves the app usable with no SMS read.
- [ ] A wrong, lost or corrupt DB key does not crash: the DB is renamed to `fincy.db.unreadable-<ts>` and the app starts fresh. No exception text, log or message contains the key.
- [ ] The ledger file is not readable as plain SQLite.
- [ ] Release builds contain no debug sample loader (`release_isolation_test.dart`).

## Gmail (unit and widget tests; fake `http.Client` and fake authorizer)
- [ ] Query holds bundled and user senders and `after:`; a long list splits into several queries; `@domain` entries lose the `@`.
- [ ] Multipart picks `text/plain`; HTML-only is converted to text; base64url with and without padding; attachments skipped.
- [ ] First run reads 12 months; catch-up starts at last sync minus a day; a message id seen twice is ingested once.
- [ ] Revoked token, expired token (one retry), offline, 5xx and 429 (1, 2, 4 s then stop) each end in the right state with the last-sync time unchanged.
- [ ] Unlink revokes, clears storage, optionally removes email-only rows; sign out and account deletion unlink.
- [ ] Onboarding step `email`: disclosure text shown before consent; cancel and failure notes; "Not now" advances. Settings: add sender validates, remove, Sync now, Reconnect, Unlink sheet; 320 dp at 200% text.
- [ ] On a device with the owner's Google Cloud config (`GMAIL_SETUP.md`): link, first read, revoke in the Google account, reconnect.

## Milestone 2: services (unit and integration tests)
- [ ] **Auth and session:** sign-in creates the user and device; refresh rotates; reuse of an old refresh token revokes the family; logout and logout-all revoke; identity conflict gives 409; a provider outage gives 503; rate limits per IP, device and hashed number give 429; a migration drift test fails if entities and migrations differ.
- [ ] **Purchases and webhooks:** every store state maps to access or no access; the same token or notification twice; out-of-order notifications; account link missing or owned by another user; refund then a stale active snapshot stays revoked; newer event time reinstates; Apple resubscribe after a refund; sandbox rejected in production; the entitlement token `exp` never passes `valid_until`; the reconcile job expires lapsed rows and purges payloads older than 30 days.
- [ ] **Split limit races:** concurrent split posts at the limit, concurrent invite accepts at the 50-member cap, a ticket reused or used early; Free gets 402 on the 6th split, Premium 201.
- [ ] **Registry privacy:** a hash that differs from the stored key; 403 without opt-in for both calls; below 5 voters returns `{ total: 0 }`; opting out drops a voter from the count.
- [ ] **Account deletion:** each deleted, anonymised and kept item in `SECURITY.md` §6; reconcile, webhooks and voided notifications after deletion create nothing; a failing hook rolls the delete back; other members' balances still add up and can be settled to zero (a settle-up with a deleted account only pays down what is open); the same number can sign up again.
- [ ] **Offline premium (app):** token verified; wrong `sub` ignored; grace ends at 72 h; a set-back clock does not extend it; a forward jump does not stick; sign-out clears; a failed wipe still shows Free.
- [ ] **App lock (app):** locks on cold start, after sign-in, after 60 s and after a set-back clock; unavailable device check stays locked; unlock needs a successful check.
- [ ] **Engine v3:** budget usage over the IST month boundary, rule normalisation (messy payee and UPI id), recurring needs 3 months within 10%, `wipe()` empties the ledger, v1 to v3 and v2 to v3 migrations.

## Smart ledger (unit and integration tests)
- [ ] **New template:** its positive fixture, a promo or declined negative, and the safety cases (amount equal to balance, wrong verb, amount of ₹1 crore or more fall back to the unsure reader). Gate fixtures include hyphenless senders and a 5-character hyphenless header (rejected).
- [ ] **Generic fallback:** reads a directed message as unsure; no direction gives `needsReview`; promos and declines never reach it; "Looks right" clears the unsure mark and survives a rescan; a read from an unlisted sender stays `needsReview` (out of totals) until "Looks right", and a bank SMS for the same payment counts only once; "Not a payment" leaves totals, review and unsure, and Undo restores it.
- [ ] **Companion SMS:** `XXX773` and `XX2773` merge; different bank, amount, direction or more than 10 minutes do not; two real same-amount payments stay two rows.
- [ ] **Rescan:** runs once after a bundle version rise; stored messages are skipped, skeletons that now parse are upgraded, transaction ids, decisions and budgets are unchanged.
- [ ] **Email after a bundle rise:** Gmail lists the whole 12-month window once; mail read as unknown, rejected or no payment by the older bundle is fetched again and an unknown event that now parses is upgraded in place; parsed mail is not fetched again.
- [ ] **Merchant entry:** every alias matches its sample (data-driven test); ambiguous names (a common first name as a UPI ID) are not read as brands.
- [ ] **Detector (transfers, patterns):** a fixture with two synthetic users, one that must trigger it and one that must not; arrival order does not change the result; a user decision wins and survives a re-run.
- [ ] **Own-name rule:** off for a one-word name; a middle name never stands in for the surname.
- [ ] **Engine `open`:** runs no query (a wrong key still fails at the bootstrap probe).
- [ ] **Any engine change:** run the full app suite too (`flutter test` in `mobile/`), not only `dart test` in the engine.
- [ ] **Bank requests (backend):** length 2-80, 5 per user per day, rows removed by account delete.

## Scan to pay (unit and integration tests): only when re-enabled
Scan to pay is switched off (#92, #94). Run these only if you turn it on again. Tests that cover the kept code override `scanToPayAvailableProvider` to `true`. While it is off, test that Home, Settings and the gesture guide show no scan entry and that `/scan` and `/scan-guide` go to Home. Settle up has no UPI payment: it only records "I paid" and "They paid" (#93).
- [ ] **QR tampering:** UPI URI with a repeated key (in any case), control character, userinfo or a non-`upi` scheme is rejected; Bharat QR with a bad or missing CRC is rejected; a valid one parses and a scanned UPI URI is forwarded as scanned, a Bharat QR as a `upi://pay` URI built from its parsed fields.
- [ ] **Scan retention:** matched scans are kept; a payment read hours after its scan still matches by its own time, unmatched scans are deleted after 90 days; precedence userTxn > userRule > transfer > scan > merchant > pattern > keyword; schema v4 to v5 upgrade.
- [ ] **Lock path:** while locked, the scan route opens and every other route redirects to `/lock`; closing the scanner while locked goes to `/lock`, not Home.
- [ ] **Hand-off:** Android `openUpiPayment` and the iOS handler accept only `upi://` (and show a chooser when there is no default UPI app); the tile, widget and shortcut launch the scan route once and do not reopen it on activity recreation.
- [ ] **Gallery:** the Android photo picker flag is set, and the cached copy (and its folder when empty) is deleted after the read, on success and on failure.
- [ ] **Permission states:** camera granted, denied, permanently denied and no camera hardware each show the right screen; the gallery route works without any permission.

## Subcategories (unit and widget tests, #224)
- [ ] **Store:** a pick sets category and subcategory; "Always" gives it to every payment of the payee, new ones included; a plain choice beats the merchant's; Undo restores; v1-v14 to v15 migration; deleting one leaves the plain category.
- [ ] **Totals:** budgets, tips, Compare and month totals do not change with a subcategory.
- [ ] **Pick:** chips open and close, "Just {category}", "+ Add", search, Yes keeps it (deck, notification, swipe).
- [ ] **Show:** rows, payment page, filter with Not set, breakdown rows that sum to the slice and open their own payments, CSV column.

## Income categories (unit and widget tests)
- [ ] **Direction:** a credit's category sheet lists only income categories (guess first, no scope switch, no New or Create row); a debit's sheet never lists them; `setCategory` rejects a wrong-direction key.
- [ ] **Show:** a sorted credit shows the pill, why-line and row word; `other_income` or `other` with source none shows none and the row says Received; the CSV has the income category or a blank.
- [ ] **No new questions:** Just paid and Today never ask about a credit; Insights income totals and refund linking do not change with a category.

## Category questions (unit and widget tests)
- [ ] **Which payments:** only effective spend with no category source, not excluded, not in a clubbed group; credits, transfers, card bills, `needsReview` and sorted payments never appear; old (history) payments do.
- [ ] **Grouping and key:** one question per payee (UPI ID first, then name, normalised like a rule); the key comes from the stored row's payee; no payee gives `txn:<id>`, a null `rulePattern` and an answer of "Just this payment" only.
- [ ] **Guess:** shop words, a person name and a 10-digit UPI ID give the right guess and `GuessReason`; no match gives `none`; the four `likely` chips have no repeats.
- [ ] **Order and snooze:** newest to oldest by the payee's latest unsorted payment (#200), then snoozed; a newer uncategorised payment ends a snooze; `wipe()` clears `question_snoozes`; v10 to v11 migration.
- [ ] **Answering:** Always writes a rule and clears every payment of the payee; Just this payment clears one; Undo restores both (`removeRule`, `clearCategory`); a created category is kept.
- [ ] **Cards:** Yes, Change flip, search, Create replaces New category while typing, More sheet, swipe right and left, no-guess spring-back, reduced motion, Full view snapshot, progress and the done state.
- [ ] **Snackbar:** action, duration, hide before action; a test fails on `SnackBar(` outside `fincy_snack.dart`.

## Payment alerts and popups (unit and widget tests; JVM tests for Kotlin)
- [ ] **Engine:** `payment_prompts` marks (`markNotified`, `markCleared`, `markHandled`, `clearHandled`, `snoozeToday`); `buildTodayPayments` order and the IST day edges (23:59 and 00:00 IST); `alertPlan` gives `show`, `newIds`, `clear`; `setCategory` and `clearCategory` mark and clear handled; `deleteTransactions` and `wipe` clear prompts; today payments are not Just paid questions; `notifyExternalWrite` re-emits on a second engine on one file; v11 to v12 migration.
- [ ] **Alerts service:** a failed post leaves the payment in `newIds`, a failed cancel leaves it in `clear`; with hidden amounts the text has no digits after the rupee sign (child and summary); the public text carries no amount or payee; the stored flag is honoured on the first sync; the switch writes the key, tells the host and cancels all when off.
- [ ] **Kotlin:** `AlertLayoutTest` (child, summary, timeouts), `AlertsSwitchTest`, `IngestLeaseTest` (owner keyed, double and non-holder release), `LeaseOwnerSlotTest` (late and still-waiting acquires of a closed engine are refused), `SchedulesTest` (kick during and after a run, many kicks give one extra round, timeout retry, `ReadSignal`), `SmsReceiverGateTest`, `ContractHostTest`, the launch-route extra (`/txn/<digits>` only).
- [ ] **Split sheet (#168):** popup header, source line, edit and close buttons, how row and step, pinned line (equal, get back, owe, not in the split, mismatch); a save for each type (percent, another payer in a group, share 0 in a group) and share 0 without a group (blocked); nobody picked is rejected; a stale person (`invalid_members`, `not_connected`) says "People changed", refreshes and writes no device entries; Save stays visible at 320 dp, text 1.5 and keyboard up; the page keeps its amount and note fields and opens the how step in a sheet.
- [ ] **Split:** `SplitForm` as a page and in the popup (inline countdown, ticket retry, limit, savedLocal marks handled, a failing `markHandled` keeps the save); the Split pill on Home and Full view at 320 dp and 200% text.
- [ ] **Background entry:** `runBackgroundEntry` reads SMS and the notification queue, classifies, syncs alerts and, for a linked Gmail, runs the silent incremental `pollBackground()` (#159: no prompt, no visible Gmail state change, 30 s budget, 15 s per request); every catch-up runs under the lease and releases it on failure; a missing key ends the round with nothing written (key store and folder unchanged); `Locked` counts as Ready.
- [ ] **Gmail background alerts (device, #159):** with alerts on, notifications granted and Gmail linked, a Rs 1 UPI payment that sends only an email gives an alert within seconds when Notification access is on (Gmail's notification wakes the read; its text is never read); without Notification access the alert comes within about 15 min (periodic job); a burst of mails gives one alert batch (one read plus at most one follow-up); Gmail in Reconnect state means no background job and no Google screen; unlinking Gmail, switching alerts off or a wipe stops the job.
- [ ] **Notification access nudge (#160, device, Android):** with payment alerts on and Notification access off, Home shows "Get instant payment alerts · Turn on Notification access" and Settings > Payment alerts says it is needed; Allow opens the disclosure, then Android's Notification access screen; switching Fincy on and coming back removes the nudge and the subtitle at once (no restart); the close button hides the notice for 7 days (still hidden after a restart); with alerts off or on iPhone it never shows; Settings > Notification access has an "Open Notification access" button that opens the system screen directly while access is on and after the disclosure while it is off; with RECEIVE_SMS also missing, both lines show with their own Allow, no overflow at 200% text.
- [ ] **Bootstrap `allowFreshStart: false`:** missing `ledger_db_key`, missing `fingerprint_key`, a wrong key (`SQLITE_NOTADB`) and a missing file each throw `FreshStartRefused` with keys and file bytes unchanged; the default path is unchanged.
- [ ] **Yes button (#162):** Dart `applyAlertAccepts` (sorted yes marks handled, a guess with a payee writes a rule, a guess without one sets the category, a stale or unknown id and a changed suggestion write nothing, an applied, stale or unknown tap is acknowledged and leaves the queue, a failing item stays queued and does not block the others, a failing host never fails the catch-up, a wipe empties the queue), `writeTodayAnswer` (the deck's three-way write), `alert_text` accept fields; Kotlin `AcceptQueueTest` (add, peek leaves entries, ack by id and category keeps a newer answer, dedup by id, corrupt lines), `AlertLayoutTest` (accept, split, change order) and `ContractHostTest` (`pendingAlertAccepts`, `ackAlertAccepts`).
- [ ] **Yes on a notification, app killed (device, Android, #162):** with a payment notification showing a guess or a sorted category, force-stop Fincy, tap "Yes, {category}": the notification goes at once (and the group summary with the last child), nothing opens; within seconds the payment is no longer in Home's Today deck and its category (or a rule for the payee) is set; repeat with the app open and unlocked, and with the app locked; tap Yes on a payment already handled in the app: nothing changes and nothing crashes; two quick taps, or one on each of two payments: each applied once; amounts stay masked in the notification when Mask amounts is on.
- [ ] **Popup:** `PaymentPopup` (app lock gate and failed unlock, signed out, absent payment, Change, Split, write failure stays open, close paths, reduced motion), `parsePopupArgs` / `runPopupEntry` (bad args close), `consumeLaunch` (accepted and rejected routes, cold-start dialog), Kotlin `PopupRequestTest`, `ScanLaunchTest` and `ContractHostTest` for `openAppAt`.
- [ ] **Today:** `TodaySection` and `TodayPage` (hidden until first read, header count and total, masked amounts, Yes, sorted card, Change, Split, Later, Undo, `/today` at an id, done state, IST midnight rollover, 320 dp and 200% text); `FullViewLink` / `DeckTopBar` keep the Just paid keys.
- [ ] **Settings switch:** on needs notification permission (denied stays off with the snackbar), the disclosure dialog (Continue and Not now), revoked then re-granted shows off then on, `applyNative` sends flag and OS permission, re-applied at first frame, resume and Ready.
- [ ] **Device (release QA, not in CI):** a real bank SMS with the app closed posts one notification and stacks with the next; the receiver is off with alerts off; the iOS Swift builds (never compiled yet).

## UI (widget tests)
- [ ] Each screen and shared component: safe-area padding, text scale 2.0, 320 × 568 dp, dark theme, keyboard open, every data state, long text and a very large amount — no overflow (`UI_RULES.md` §6).
- [ ] Token test (`test/app/no_raw_style_test.dart`): no raw colours, font sizes, durations or numbers other than 0, 1 and infinity outside `lib/app/theme/`, and no import of the removed orb, ring, dot, flip or flight parts.
- [ ] Look: ink and paper themes, 320 dp wide, text scale 2.0, reduced motion; render with `test/support/shoot.dart` (`FINCY_SHOTS=<folder>`) and compare with `docs/design/mono/picks/`.
- [ ] Ambient motion: a test with a `ProviderScope` overrides `ambientMotionProvider` to false, or `pumpAndSettle` never returns.
- [ ] Settle-up with several payments: two or more payments plus cash, a part above what is left refused, one payment over two settle-ups, more than is due, delete releases only that settle-up.
- [ ] Custom budgets: each period, categories and payees together count a payment once, a past dated budget shows as finished, v15 to v16 upgrade.
- [ ] Split allowance: open, wait, limit; no answer, offline and a 404 from an older server all open the form and the wait appears on save; editing never asks.
- [ ] Onboarding flow, including the permission-denied path.
- [ ] Dashboard with no data, little data, and lots of data.
- [ ] Correction flow updates the category and future suggestions.
- [ ] Amounts are displayed in Indian format (`₹1,00,000`).

## Day-one setup (engine and widget tests)

- [ ] Suggested budget: current month never used; a month the payments start in after the 5th IST is left out; none with no complete month or no spend; matches what `budgetUsage` counts.
- [ ] No suggestion while history is read; no budget exists until the tap.
- [ ] Import with nothing found says so; next-step rows work inside sign-up and outside it; unread senders lead to the bank request.

## Before release
- [ ] Release builds work on both platforms (`flutter build appbundle`, `flutter build ipa`), with obfuscation and minification checked.
- [ ] Google Play SMS permission declaration and Data Safety form are reviewed.
- [ ] Migrations are tested on a DB from the previous version.

## Release QA (devices, before every release)

Milestone 2 device checks: the Orb shader on a low-end Android GPU (GLES, mediump precision); Truecaller one-tap (`getBackgroundMode`, error code 2 meaning declined, the user-info format); real Play and App Store purchases with the account link, restore, refund and a webhook; app lock with and without a screen lock; phone OTP auto-read.

These behaviours depend on real OS and OEM behaviour that unit and integration tests cannot reproduce. They are not run per feature (`DECISIONS.md` #32). Run them on real devices before every release (`DECISIONS.md` #33).

### Android
- [ ] SMS permission granted, denied, "don't ask again", and revoked from settings mid-use.
- [ ] Notification access enabled and disabled.
- [ ] Live SMS while the app is open (#134): a bank SMS appears as a row within about 1 s, with no pull. After the app is closed and reopened, missed SMS appear quickly; opening with nothing new does no read.
- [ ] Open and short pull with a few new SMS finish in under 1 s; the pull spinner never waits for Gmail.
- [ ] Gmail while open (#141): a bank mail (for example a slice payment under ₹500) shows within about 20 s with the app open; nothing is fetched while the app is in the background.
- [ ] Background reading (later, with `RECEIVE_SMS`): live SMS processed in the background, swiped away, and after a device reboot.
- [ ] Home order and month warning (#154-#158): Home reads calendar, Today, Just paid. With uncategorised payments in an older month, the line shows under the header on Calendar (that month), Transactions (a past range), Compare, Save more, Habits and Trends, stays pinned while the body scrolls, and shows nothing at 0. Categorise opens Just paid Full view for that period only, with the same count as the line. Categorising the last payment makes the line disappear. Just paid on Home covers this month and last month (#221).
- [ ] Yes flight (Just paid, Today, Full view): the deck resizes smoothly with the card flying away, the next card never draws at the fly-away offset, and a failed save brings the card back at its size.
- [ ] Doze or battery saver enabled, plus OEM battery optimisation (Xiaomi, Oppo, Vivo, Samsung).
- [ ] Historical scan: interrupted mid-way (kill app), then resumes from the cursor without duplicates. A failure in the middle of a page is retried, not skipped.
- [ ] Revoking consent disables the receiver component (no broadcast arrives) and purges the queue.
- [ ] With `HEADLESS_DRAIN_ENABLED` off, the queue drains and catch-up runs on the next app open.
- [ ] A headless write refreshes an open UI (`ledgerChangedElsewhere`).
- [ ] RCS: do target banks' alerts arrive via `SMS_RECEIVED` and the SMS store?
- [ ] Large inbox (10k+ SMS): scan time, memory, and no ANR.
- [ ] Dual-SIM device.
- [ ] Minimum supported Android version and the latest version.
- [ ] Only if Scan to pay is turned on again: the home-screen widget (long-press home > Widgets > Fincy > Scan to pay), the Quick Settings tile and the long-press shortcut each open the scanner; Samsung side key > Fincy > gear > Scan to pay opens the scanner (One UI 7+); Nothing double-press power > App shortcut > Scan to pay; the app list shows one Fincy icon only (no "Fincy Scan"); camera permission prompt (grant, deny, don't ask again, revoke in settings); the system photo picker with a UPI QR screenshot; a real UPI QR hands off to the default UPI app and to the chooser when none is set; locked phone and locked app both go to the lock on close.
- [ ] **Swipe deck motion (S24 at 120 Hz, compact and Full view, #129):** on Home Just paid and Today, and in Full view (Just paid, Today, the linked review): drag slowly and fast; a slow and a fast fling; let go short of the threshold (spring-back, no swing past rest, no pause where it was let go); Yes by button and by swipe; Change (the flip); Later. The next card shows its content during the whole flight (never an empty card), and no card jumps in height on the first frame of a flight or a flip. Nothing stutters at 120 Hz; the previews and glow follow the finger. A flip resizes the deck from its first frame straight to the other face's height (no grow-then-shrink); Change then back mid-flip turns the resize around without a kink. A single Today card has no empty space under it; "Pick a category first" opens a row under the card and it closes again when the hint goes, the card keeping its size. In widget tests, a size animation is checked frame by frame (16 ms): no frame over a fifth of the change, one way only, never past the end (`deck_smooth_test.dart`).

### iOS
- [ ] The Shortcuts automation setup works as designed, and a bank SMS reaches Fincy through it, with the app in the foreground, in the background and not running.
- [ ] The automation is removed or disabled: Fincy notices and tells the user.
- [ ] Bank statement import and manual entry produce the same transactions and categories as on Android.
- [ ] Every feature in the release works on iOS as on Android (`CODING_RULES.md` §2).
- [ ] Minimum supported iOS version and the latest version.

- [ ] Logs (logcat / Console) and network traffic (proxy) show no SMS text, OTPs or full account numbers.

## Deleting a hand-added entry (#202; unit and widget tests)
- [ ] Delete removes the row and its classification, decisions, prompt and group membership; a message-made row and an unknown id return `notManual`; a split or settlement link returns `hasSplit`.
- [ ] Groups: clubbed of three keeps two; of two goes; a suggested one is dropped and found again; shrinking onto an existing member key (a `separate` set) still deletes.
- [ ] Widget: confirm, cancel, a failed save, the alert cancel (and its failure) and the split-first dialog at 320 x 568 and text scale 2.

## Same payment link (#225; unit and widget tests)

- Two readings linked count once in the ledger, month, budgets and balance checks; the ledger still settles. Undo restores both rows exactly, chains included, and keeps what the user changed since.
- The kept payment: a split, settle-up or clubbed group first, then not "not a payment", then read from a message, then the opened one. Both tied: nothing changes.
- A rescan keeps the link; a later message near either reading joins it; a second real payment and a second statement row stay their own.
- After any change to linking, undo or the email delete, run the random sequence test in `same_payment_test.dart` with more seeds (`SEEDS`, `SEED`). Seed 1200249 is known to fail on which link stores a filled value; rows and totals are the same.
- The page of the copy's id shows the kept payment; the picker's empty and error states; undo from the snack and from More.

## Payment notification swipe (#169, #170)
- [ ] Android 14+: one swipe on a payment notification confirms the shown category; a group swipe or "clear all" confirms nothing; a swipe while locked or at the self-clear time confirms nothing. Android 13 and older keep the Yes button.

## Splits full (unit, widget and integration tests; #175-#181)
- [ ] Backend: split create with date, note and `fileIds`; edit and delete; list paging and cursor; month summary; group rename, member removal, leave and delete with `balance_not_settled`; invites (accept, reject, cancel, 24 h re-invite, `group_full`); connections; lookup (formats, deleted user, rate limits, body not logged); files (type, size, ownership, one attach, 404 outside the group or split, left member, purge, S3 adapter against a fake client); push (token upsert and move, events, `split_push` off, invalid tokens, account deletion).
- [ ] Settle up from Overview: one group, several groups, parts in opposite directions, a part outside groups, a smaller and a larger amount, a zero total with open parts (`paise: 0`), a member who left, a deleted account, retry, two requests at once, delete from a group row and from the person history (`settle-overview.test.ts`).
- [ ] Engine: `splitShare` sets `effectiveAmountPaise`; `monthSummary`, `budgetUsage` and `summarizePeriod` use it; a decision just written counts in the same run.
- [ ] App: the drawer from every entry; swipe (leftward opens, vertical scrolls, rightward does nothing); two-person quick choices; date and note; share relink on edit and delete; owed and lent figures on Splits and Home (the chip hides when offline); invites inbox; group settings; tab order and reset.
- [ ] Widget tests override engine streams and providers with fixed values; no emulator.

### Splits full: release QA (devices)
- [ ] Android and iOS: the system contact picker returns one contact with no permission prompt; the camera and photo picker work; a photo uploads and shows for the other member only; an invite message opens SMS, WhatsApp and the share sheet.
- [ ] iOS (APNs key in Firebase) and Android push: invite, accepted, split added, edited, deleted, settlement; foreground, background and killed app; tap targets.
- [ ] A network capture shows no contact list and no number other than the one in the lookup.
