# Fincy — Common Footshots

Mistakes that are easy to make in this project and costly to fix later. Add new ones when you hit them, and include the fix.

## Money and data
- **Storing amounts as `double`.** `0.1 + 0.2 != 0.3`, and totals drift. Store **integer paise** (`int`), and convert to rupees only for display.
- **Parsing the wrong amount.** Many SMS contain both the transaction amount and the available balance (`Avl Bal Rs 12,345`). Extract by context, not "first number found".
- **Treating every amount as an expense.** Promotions, offers, payment reminders, loan ads and OTPs all contain amounts. Classify the message first, then extract.
- **Indian number grouping.** `1,00,000` is one lakh. A naive `#,###` parser breaks on it.
- **Timezones.** SMS timestamps are device-local. Store UTC, and display in local time. Watch for 23:30 IST becoming the next day in UTC when grouping by day.
- **Two-digit years and ambiguous dates.** `07-11-26` could be DD-MM-YY or YY-MM-DD depending on the bank. Use per-template formats, never global guessing.
- **Inventing data.** If the merchant or reference is missing, leave it null. Do not fill in plausible values.

## Deduplication
- **Merging on amount + time alone.** Two ₹50 chai payments a minute apart are two transactions. Prefer UTR or UPI reference, then account + direction + amount + time window + counterparty.
- **Double counting SMS + notification.** One payment often produces both. Reconcile into one canonical transaction and keep both source events.
- **One payment, two apps (2026-12-23).** A UPI app and the bank's app both post a notification for one payment, so one channel does not mean one payment. But two shops paid the same amount are two payments, and a second app joining late, on an email's 6-hour window, swallows a real payment. The rules are one table on `matchAcrossChannels`; change the table, not a branch. A doubtful second row is held as `twin:<row id>`, so a later SMS can still count it. An SMS on the row is no reason to skip the payee check: the row then holds the SMS's payee, so compare a second UPI app with what the first UPI app said, in every arrival order. A row the user confirmed keeps `needsReview` in the table (the decision is in `user_decisions`), so matching code must look for the decision too.
- **Known limit: a brand beside a legal name, with a late bank app (2026-12-23).** Google Pay says "Swiggy", the bank's SMS and app say "BUNDL TECHNOLOGIES", and the bank app posts more than 2 minutes later: in some arrival orders the payment counts twice. Fincy cannot tell this from two shops paid the same amount, and holding every such row would hide real payments, so it is left (decision 224). "Not a payment" on the second row fixes one by hand.
- **A bank app is not the paying bank (2026-12-23).** bob World or PNB ONE can pay from another bank's account. An alert that names no account has no known bank, so the SMS or email that names the account joins it and gives the row its bank. A message that is not clear (offer, doubted, unlisted sender) never renames or holds a counted row. A statement line of another bank matches only when both payees agree or both quote the same UTR.
- **A phrase elsewhere in a message (2026-12-23).** "Paid you ₹20" makes a credit only when it holds the amount being read and no debit word stands outside it: a footer about an older payment must not turn a debit into income.
- **Unbounded gaps (2026-12-23).** `\s*` after a line start or keyword is quadratic on a long run of spaces or blank lines, and repeated optional groups can backtrack without end. Bound both, and test with 50 KB through the parser.
- **A From header is not one regex (2026-12-23).** A name or a nested comment can hold a bank's address. `fromAddress` walks quotes, comments and brackets, and refuses a header that leaves one open or holds two addresses.
- **Words in a shop name (2026-12-23).** "New", "Shree" or a trade word proves nothing, and a substring match makes "Ram" agree with "Ramesh". `PayeeBook.agrees` compares whole words, or a prefix of four letters or more.
- **Refunds and reversals as income.** A refund should link to the original debit, not inflate income.
- **Failed then retried payments.** "Transaction failed" followed by success means one debit, not two (and not zero).
- **Attach-on-arrival matching.** Deciding "this event belongs to that transaction" when it arrives makes results depend on arrival order. A newest-first scan processes refunds before their purchases, which then never link. Re-derive the neighborhood from the set of events every time (`Reconciler.reconcile`).
- **Live SMS and inbox rows disagree.** The `SMS_RECEIVED` copy has no inbox `_id` and a different timestamp from the stored row. Identity by `_id` alone, or by (sender, body, time), double-ingests or collapses. Use the inbox `_id` when known, else a keyed fingerprint within a tolerance, then backfill the id.
- **Notification keys are reused and updated in place.** Apps reuse one notification id across payments. A notification key alone is not an identity, and never a merge reference. Use key + content fingerprint.
- **`sbn.key` as event identity.** Some apps reuse one notification id, so `user|pkg|id|tag|uid` is identical for different payments: the second was dropped as a duplicate (and the unique `(channel, external_id)` index would reject it). The engine builds the identity as `key|postedAtMillis`; a genuine re-post (same text inside the window) is still caught by the fingerprint dedupe.
- **Union-find through an unknown direction.** An unknown-direction event sharing one UTR with both a debit and a credit (own-account transfer) chain-merges them. Keep it alone and flag `ambiguousStrongMatch`.
- **Drift reads `dateTime()` columns back in local time.** Call `.toUtc()` on every DateTime read from the store, or month boundaries and ordering shift on non-UTC devices. Tests assert `isUtc`.

## Privacy
- **Logging raw SMS.** `print(sms.body)` during debugging ends up in logcat, crash reports and bug tickets. Use the redacting logger only.
- **OTPs in storage.** Drop OTP messages at classification. Never persist them. The native gate drops credential shapes before disk. The one accepted exception (`DECISIONS.md` #7): an OTP that carries an amount and evades the shapes may sit encrypted in the native queue for up to 72 h, deleted on ack.
- **"OTP" appears in real debit alerts.** Many bank alerts end with "never share your OTP". Matching the word OTP drops genuine transactions. Match high-precision credential shapes ("123456 is your OTP"), not the word.
- **`FormatException` prints its source.** `int.parse` on a captured group throws with the message text inside, which then ends up in logs. Use `tryParse` and sealed results, and log enums only.
- **Kotlin `data class` prints its fields.** A generated `toString` on a type holding the SMS body leaks it into logs. Pigeon emits `data class` DTOs too. Never use `data class` for text-carrying types, and build Pigeon DTOs only in `ContractHost.kt`.
- **WorkManager input `Data` is unencrypted.** Never pass message text as work input. Pass nothing; the read takes the text from the SMS inbox (#144 dropped `PendingQueue`).
- **Real SMS in fixtures.** Never commit real personal messages. Write synthetic fixtures.
- **Hashing is not anonymisation.** UPI IDs and phone numbers are low-entropy. Plain hashes can be brute-forced. Use keyed HMAC plus cohort thresholds for anything shared.
- **Uploading raw content "just for debugging".** The default is no raw SMS off-device, with no exceptions in production builds.
- **UPI ID "verify" APIs to categorise payments (checked 2026-12-07).** Juspay Verify VPA 360, Decentro, Razorpay and Cashfree can return a merchant's MCC, which looks like a perfect category source. They all run on NPCI's Validate Address, and NPCI's UPI consolidated circular says it may be used "only when the User intends to pay" and that "stand-alone use of Validate Address is not permitted". Fincy sees payments after they happen, so every lookup would be non-compliant, and the provider would cut the account off. For a person's UPI ID the lookup also returns their bank name, a non-user's personal data under the DPDP Act, and sends SMS-derived data to a third party (Play SMS policy). Do not use them for enrichment. The compliant MCC source is a scanned merchant QR (`mc=`, `DECISIONS.md` #89).

## iOS
- **An App Intent that returns a value.** iOS then asks "Allow … to output …?" on the first run, which a locked phone cannot answer, and the message is lost. The ingestion intent returns nothing (`IOS_INGESTION.md` §2).
- **Intent compiled into a plugin or pod.** It can go missing from the Shortcuts action list. Keep it in the main app target.
- **Screen Unknown Senders on.** Bank SMS from business names are screened and the automation never runs. Setup must check for it.
- **Queue file unavailable before first unlock.** With the default data protection class, writes fail after a restart until the user unlocks. Use a class that allows writes after first unlock.
- **`getTemporaryDirectory()` is not where the iPhone picker copies a file.** It answers `Library/Caches`; `UIDocumentPicker` in import mode copies into `tmp/<bundle id>-Inbox` (`Directory.systemTemp`), and one of them may be named through `/private`. Check both roots and follow links before comparing paths (`pickedCopyRoots`, `discardPickedCopy`).

## Android and platform
- **Assuming the manifest permission equals Play approval.** `READ_SMS` / `RECEIVE_SMS` are restricted. Without an approved declaration the app is rejected. Treat it as a release gate.
- **A bank's app changes its package name.** HDFC moved from `com.snapwork.hdfc` to `com.hdfcbank.android.now`, and its notifications were silently ignored. Check every allowlisted package against Play before a release, and keep the old one while phones still have it.
- **An app with no bank must not carry a bank's name.** Its name marks an "unknown bank" row that merges with any bank, so naming the app "MobiKwik" would make every MobiKwik wallet SMS merge with anything. `notification_apps_test.dart` checks it.
- **An AutoPay notice is not a payment.** "UPI AutoPay successfully created towards X ... for Rs. 2,250" arrived beside the real debit from another bank and was read as a second payment. An AutoPay that is created, changed, paused or revoked moves no money unless the message also says debited, credited, deducted or executed (`_noticeUnlessCompleted`, `autopay_notice_test.dart`).
- **Sorting a held guess confirms it.** Choosing a category on a payment held in review also counts it, and the "Not a payment" button then went away, so a misread notice could not be taken out again. The More menu offers "Not a payment" for every payment Fincy read.
- **Reading SMS through the notification listener.** Adding Google Messages or an OEM messaging app to the listener allowlist reads SMS without the SMS permission. Play bans deriving SMS data "using alternative methods", and it can cost the SMS exception. Allowlist bank and UPI apps only.
- **SMS-derived data in third-party SDKs.** An analytics event like `txn_categorised {merchant: …}` or a crash breadcrumb holding an amount sends SMS-derived data to a third party. Play allows SMS data only for core features, never for analytics, ads or resale. Log enums and counts only.
- **Heavy work in `BroadcastReceiver.onReceive`.** It has about 10 seconds and runs on the main thread. Use `goAsync()`, do only the gate and the encrypted queue append on a background executor, kick WorkManager, then `finish()`.
- **WorkManager `KEEP` drops triggers.** An SMS arriving while a drain is running is ignored until the next kick. Use `APPEND_OR_REPLACE`.
- **One poison event blocks the queue.** A batch-wide transaction, or an event that always throws, stalls every event behind it. Use one write unit per event and dead-letter after 3 faults, with a systemic stop so a bad release cannot dead-letter everything.
- **SMS `_id` is reused.** The Android SMS table has `INTEGER PRIMARY KEY` without `AUTOINCREMENT`, so after the newest message is deleted the next one takes its id, at or below the catch-up high mark. Reading strictly above the mark skips it, and id-only dedup calls it a duplicate. Before each catch-up, run one separate overlap probe (`catchUpOverlap`, 50 ids below the mark) and dedup on (inbox id, received time) (#59). The probe's page is not counted: it skips non-financial messages (they never dedupe and would bump `ingest_stats` every run) and counts only messages that turn out new. Do not put the overlap back into the main pass: it inflates the import counts.
- **Page cursor committed with the last event.** A failure in the middle of a page is then skipped forever. Advance the cursor per event, only to the last contiguous success.
- **Two engines, one DB.** The UI and headless engines can both open the Drift file. Use IMMEDIATE transactions with the identity check inside, and refresh UI streams via `ledgerChangedElsewhere` → `notifyExternalWrite()`.
- **Pigeon's codec is not a storage format.** Queue rows need their own schema version so rows written by an old app version still decode.
- **Expecting the Flutter engine to be alive.** When an SMS arrives the app may be dead. Native code must queue the event safely, and Dart processes it later.
- **OEM battery killers.** Xiaomi, Oppo, Vivo and others kill background work aggressively. Test on real devices, and support catch-up via historical scan from the last cursor.
- **Re-scanning the whole inbox.** Keep a processing cursor. A full rescan is slow and causes duplicates.
- **Ignoring revocation.** The user can revoke SMS or notification access at any time from system settings. Check on resume and degrade gracefully.
- **Accessibility Service or default-SMS-app workarounds.** These are policy violations, not solutions. Do not use them.
- **Platform channel drift.** Changing a method name or payload on one side only fails at runtime, not compile time. Keep the contract in one documented place and update both sides.
- **Gradle 8.14 does not run on Java 25.** `npm test` runs its Gradle step through `tool/java17.sh`, which picks an installed Java 17 (CI's version). `/usr/libexec/java_home -v 17` answers a newer JDK when 17 is missing, so check the version it returns.

## Parsing engine
- **One giant regex file.** It becomes unmaintainable within a few banks. Use per-bank templates, versioned and data-driven.
- **Hardcoding sender IDs only.** Sender IDs change (`VM-HDFCBK`, `AD-HDFCBK`, `JD-HDFCBK`...). Match on the stable suffix and support config updates.
- **Not bumping the parser version.** Without it you cannot tell which transactions to re-parse after a fix.
- **Calling an LLM per SMS.** It is slow, costly and leaks data. Use deterministic parsing first, and ML only for unresolved cases.
- `\b` never matches before `₹` (it is not a word character), so `\b(?:rs\.?|inr|₹)` silently misses every `₹480` amount and the text goes to `Unknown`. Write `(?:\b(?:rs\.?|inr)|₹)`. A reading that now succeeds can need a gate it never needed before (the not-completed words), and a generic reading from a payment-app notification has no account ending, so `genericCountsAlone` takes `fromPaymentApp` (2026-12-13).

## Node backend
- **Committing `.env.keys` or a plaintext `.env`.** The encrypted `.env` files are safe in git; `.env.keys` (private keys) is not, and it is git-ignored. If a key ever leaks, the encrypted values in git history are readable: rotate every secret in that env file, then re-encrypt with new keys. `tool/check-env-encrypted.sh` fails CI on plaintext values.
- **Error messages can contain request bodies.** A JSON parse error's `message` includes a fragment of the body, which can hold financial data. Never log or return `err.message`. See `backend/src/http/errors.ts`, tested in `backend/test/app.test.ts`.

- **MikroORM advisory locks must run inside the transaction through `em.execute`.** `pg_advisory_xact_lock` held on another connection, or taken outside `em.transactional`, does not serialise anything. Take the lock with `em.execute` on the transactional `em` (a per-user lock for billing, a group-row `for update` for joins), then re-read state after the lock. A concurrent test must fail without it.
- **`for update` with a populated relation locks the joined row too.** A refresh-token lock that populates `user` also locks the user row. Two transactions that each lock one token and then want the other's deadlock through it (`40P01`, a 500). Refresh takes a per-family advisory lock before any row lock (#210).
- **A revoke does not see rows a running transaction has yet to commit.** `update ... where family_id = ?` waits for the locked row, then still misses the replacement the refresh inserted, so sign-out left a live session. A revoke takes the same advisory lock as the writer, before its update.
- **A "not deleted" check holds nothing unless it locks the user row.** Read it `for share` before writing what account deletion erases, and before writing any row the deletion also writes (else they deadlock).
- **Soft delete skips database cascades.** `DELETE /v1/me` only sets `deleted_at`, so FK `on delete cascade` never runs. Each module cleans up explicitly (`cleanupDeletedAccount`), and background paths (reconcile, webhooks, voided notifications) must skip deleted users or they re-create data.
- **A throwing referral or other optional hook rolls back sign-up.** Hooks that run inside the sign-in transaction (`onNewUser`) swallow and log their own errors.

- **Never guess which row a `client_id_reused` meant.** Matching the saved settle-up by amount, day and group linked the wrong one, and failed when the server filed it under another group. The 409 carries its id (`settlementId`); without it, say the payments were not linked.
- **A lost reply is not a failed save.** A timeout after `POST /v1/splits` or `/v1/settlements` can mean the row exists. A create that moves money needs a form-scoped `clientId` with a unique index; a read-then-insert check alone loses the race. An id that lives only in the form is lost when the form is reopened: keep it until the server answers (`SaveTries`). Key it by something a reopened form can rebuild: not by uploaded file ids, which change. And the replay of a saved row can be one deleted since: do not show that as saved.
- **A settled debt can come back.** Deleting or editing a split or settle-up moves the balance of people who have left the group and are no longer told. Any new money write on a group must go through `sparingThoseOut` (#209), which also takes the group lock: without it two changes that are each harmless (pay off what they are owed, delete the split behind it) add up to a debt.
- **A total across groups is not a place to save money.** A settle-up saved outside groups hid the total while every group still showed the debt. Write the rows where the debts are (`divideSettleUp`), and never drop a person just because their parts add up to zero.

## Flutter and Dart
- **Business logic in widgets.** It becomes untestable. Keep parsing and classification in pure Dart.
- **A write after an `await` in a widget is lost when the widget is closed.** `ref` throws once disposed, and a catch-all hides it. A save followed by a local write belongs in a provider (`splitSaverProvider`), not in the sheet or page.
- **Schema change without a migration.** Existing users' DB breaks on upgrade. Always add a Drift migration and test the upgrade from the previous version.
- **drift does not wrap `onUpgrade` in a transaction.** The app killed midway kept some new columns with the old version number, so every later open failed with `duplicate column name`. `onUpgrade` now runs in one transaction that also sets `user_version`: drift sets it only afterwards, which leaves a second gap. Keep new steps inside it (`interrupted_upgrade_test.dart`).
- **Secrets in `--dart-define` or source.** These ship in the APK and are extractable. Keep real secrets server-side.
- **Analyzer diagnostics are not compile errors.** `implementation_imports` and `invalid_use_of_internal_member` do not fail `flutter build`. CI must run `analyze --fatal-infos` and the architecture tests.
- **`flutter_secure_storage` `resetOnError` defaults to true.** One decrypt error then deletes every secure entry, not just the broken one. Set `AndroidOptions(resetOnError: false)`. A read that throws is retried (3 attempts, 200 ms then 400 ms), then `bootstrap` throws `KeyStoreUnavailable` and `startApp` shows a startup error with "Try again" and "Start fresh" (confirm first). Never treat a thrown read as a missing key: a temporary Keychain or Keystore failure (for example before first unlock) would reset the ledger. Only a null, corrupt or not-32-byte value counts as missing.
- **Riverpod 3 moved `StateProvider` to legacy.** It is not exported from `flutter_riverpod`'s main library. Use `Notifier`.
- **Stale generated Drift code.** Editing `store/tables.dart` without re-running `dart run build_runner build --delete-conflicting-outputs` leaves `database.g.dart` out of date. CI runs the build and `git diff --exit-code`, so commit the regenerated file.
- **Riverpod 3 retries a failing provider.** A throwing stream or future stays in a loading state while it retries, so the error state never shows. `ledgerProvider` sets `retry: (_, _) => null`; the screen's retry button invalidates it.
- **An endless animation stops `pumpAndSettle`.** The Home hero drift never ends, so tests that settle time out. `ambientMotionProvider` is overridden off in `test/support/shell_harness.dart`; widget tests that start the real app set reduced motion instead.
- **A bottom sheet opened from a tab sits under the floating nav.** The tab's navigator is nested inside the shell. `showFincyBottomSheet` uses the root navigator.
- **Text-scale 2.0 and side-by-side buttons.** A long word ("category") cannot wrap inside half the width and overflows. Use `stackButtons(context)` to stack them. In tests the font is wide (Ahem), so this shows up there first.
- **Drift row classes shadow domain names.** Generated `Transaction` and `Category` collide with domain types. Use `@DataClassName`.
- **`drift_dev make-migrations` does not keep `database.steps.dart`.** It keeps the schema dumps and `test/drift/**/generated`, but not `database.steps.dart` or the template test. Keep the steps file in sync by hand or regenerate it after each schema change.
- **The encrypted engine opens lazily.** The key is checked only on the first query. A wrong key shows up as `SQLITE_NOTADB` (26) wrapped in `DriftRemoteException`: unwrap it. `bootstrap.dart` probes with a first query; a lost or corrupt key renames the DB and its `-journal`, `-wal` and `-shm` files to `fincy.db.unreadable-<ts>[-suffix]`, deletes older unreadable sets (undecryptable without the lost key) and starts fresh. "Start fresh" (`bootstrap(startOver: true)`) writes new keys without reading the old ones and takes the same path.
- **The DB key must never appear in exception text.** The original SQLite error can carry the `PRAGMA key` hex. Catch it and rethrow a sanitized error (`StateError` with no SQL); the bootstrap test asserts the hex is absent.
- **A provider-computed clock freezes for the process lifetime.** `nowProvider` is built once, so the month, week and relative dates stay on the day the app started. `ImportLifecycle` invalidates it on resume and at each IST midnight. Never cache `DateTime.now()` in a provider without a refresh.
- **Flutter's own pickers read the real `DateTime.now()`.** `showDateRangePicker` and `showDatePicker` open on and highlight the device's real today unless given `currentDate`, even when the app's `nowProvider` is faked. A widget test that taps day numbers in the picker then passes or fails depending on the day it runs (the Compare custom-range test broke on 2026-12-10 with the clock pinned to 2026-12-09). Pass `currentDate` from the injected clock in the page.
- **A Riverpod `.family` keeps its cached error.** Invalidating only an outer provider leaves the inner `monthSummaryProvider` family entry in error, so retry never recovers. Invalidate the family.
- **Flutter does not apply weights from a variable font file reliably.** Ship static TTFs per weight (Geist 400, 500, 600, 700).
- **Never `dart format` `lib/platform/contract.g.dart`.** It is generated and fingerprinted; formatting breaks `gen_contract --check`. Format hand-written paths only.

- **`dart format` on `lib/` rewrites `lib/platform/contract.g.dart`.** The file is generated and fingerprinted, so `gen_contract --check` and `contract_check_test` then fail. Format named hand-written paths only; if the file shows modified, `git checkout` it.
- **A widget with an animating Orb or Rings never settles.** Use `tester.pump(duration)`, not `pumpAndSettle` (it times out). The shell harness turns ambient motion off for the app; widget tests of Orb, Rings, the paywall and the Home header pump explicitly.
- **A minute-clock `Timer` in a test-owned `ProviderContainer` fails the pending-timer check.** `clockProvider` ticks every minute; a container created by the test and disposed only in `addTearDown` is disposed after Flutter checks for pending timers. Register such containers with the harness (`ownedContainers`) and dispose them after unmounting.
- **Concurrent `dart run` races on the sqlite native-assets build.** Two `dart run` processes (for example parallel worktrees or `contract_check_test` beside other tests) race in `.dart_tool` and fail intermittently with codesign or "Contract drift" errors. `contract_check_test` takes a file lock (`.dart_tool/gen_contract.lock`) and writes to a scratch directory; do not run several `dart run` for one package at once.
- **Complete a store purchase only after the server accepted it.** Finishing it first removes the only retry (the store stops redelivering) and a purchase the server never saw is lost; not finishing a rejected one makes the store redeliver forever. `409 purchase_owned` completes it on iPhone only (on Android completing is acknowledging another account's purchase, and Play does not redeliver); `400 account_link_missing` does not (Play refunds it after 3 days) and is shown once per transaction.
- **Play does not redeliver an unverified purchase.** StoreKit re-sends unfinished transactions at launch; on Android the purchase stream only reports the current session, so an app closed before the verify call loses the retry and Play refunds after 3 days. Query unacknowledged purchases at start and resume (`PurchaseController.recover`), and never acknowledge one the server refused.
- **Apple keeps one `originalTransactionId` per Apple ID, across Fincy accounts.** A renewal webhook for that id can carry a second account's `appAccountToken`: applying it by id alone gives the old owner Premium the other person paid for, and then their period "runs" and the buyer can never claim it. Webhooks and reconcile skip another account's token (#207). Deleting an account also erases `store_purchases.account_link`, so ownership rules cannot rely on it for a deleted owner.
- **A set-back device clock breaks both offline premium and the app lock.** Never judge grace or the lock timeout from the device clock alone: the entitlement high-water time is raised only by backend times, and the lock treats a clock earlier than the time it went to the background as "locked". Never store device `now` as the high-water mark either, or one forward jump makes a paying user Free.
- **A test double that is kinder than the server hides a real bug.** The re-verify screen passed its tests with an unmasked phone number, while `/v1/me` returns it masked, so the real flow sent OTPs to a masked string (the C2 bug). Build fakes from realistic server DTOs (masked phone, UTF-8 bodies like Express) and cross-check one backend-made fixture (for example a token) against the app's verifier.
- **A fail-safe that wipes on an unreadable key deletes user data.** "Owner unreadable, so assume a different user and wipe" turns a transient key-store error into a lost ledger. For user data fail open: stop the action with a retry, never wipe. Wipe only on a positively different owner.
- **A stored session survives a failed post-auth check unless you drop it.** If a check after sign-in fails (for example the data-owner read) and the code only shows an error, the session is already stored and the next start enters the app. Drop the session on that failure path.
- **Never wrap `monthSummaryProvider` (or any provider the ledger invalidates) in another provider that watches it.** A Consumer under a pushed route is paused (TickerMode off), and so are the providers only it listens to. If the ledger changes meanwhile (Add expense saves while Home is under it), the inner provider is invalidated but not refreshed. When the route pops, Home resumes inside the TickerMode build; Riverpod 3.3 rebuilds the inner provider, the outer one is invalidated mid-flush and schedules a refresh with `setState` on `UncontrolledProviderScope`: "setState() or markNeedsBuild() called during build". Debug-only, but it shows the red error screen. The fix: widgets watch `monthSummaryProvider(istYearMonth(now))` directly (the old `currentMonthSummaryProvider` that watched its `.future` is gone), and `trendsProvider` watches `ledgerProvider` and calls the engine itself. Riverpod 3.5 fixes this upstream but needs Dart 3.12. `add_expense_test.dart` asserts the save-and-pop has no exception.
- **`SegmentedButton` ignores `ButtonStyle.backgroundBuilder`.** It copies only some style fields onto its segments, so a builder-drawn selected segment never shows. Use the shared `FincySegmented` (`lib/widgets/fincy_segmented.dart`) for any segmented control.
- **State that lives only in a provider survives a wipe.** `wipeLocalData` must invalidate it (the inbox, `sourceSmsProvider`). Two traps: `invalidate` reuses the `Notifier` object, so clear its fields in `build`; and a provider that is reloading still carries the old value in `next.value`, so a listener that must not see it reads `next.unwrapPrevious().value`.
- **The session is stored before the account-switch wipe.** `authenticate` saves B's tokens first, so a kill before the new owner is stored leaves B's session on A's data. `initialAuthState` refuses a session whose `sub` is not `data_owner`; every engine must start from it, and test sessions that meet a stored owner need `accessTokenFor`.

## Android native
- **`permission_handler_android` 14.x needs AGP 9.** The project is on AGP 8.11.1, so the build fails. Pin `permission_handler_android` 13.0.1 under `dependency_overrides` in `pubspec.yaml` until the Gradle plugin is upgraded.
- **firebase-bom 35.x ships Kotlin 2.3 metadata.** Kotlin Gradle plugin 2.2.x cannot read it; use KGP 2.3.20 or newer.- **The Pigeon `InboxSmsMsg` is a Kotlin `data class`.** Its `toString` includes the SMS body. Never log it. It is built only in `ContractHost` and converted at once. The generated Dart `InboxSmsMsg` (`contract.g.dart`) has the same problem: its `toString` prints the body too. Never log or interpolate it or an `InboxPageMsg`; `AndroidBridge` converts it to `IncomingSms` at once.
- **Java `\s` and `\d` are ASCII, Dart's are Unicode.** A no-break space ("Rs.\u00a0250") matches in Dart but not in Java. `IngestGate` compiles with `UNICODE_CHARACTER_CLASS`, and `gate_fixtures.json` has an NBSP case read by both the Dart and the Kotlin tests. Keep new gate patterns and fixtures in step.
- **No `LIMIT` in a ContentResolver `sortOrder`.** Providers with strict SQL grammar throw `IllegalArgumentException`. Use `_id ASC|DESC` and cap the page in `InboxReader`.
- **`gradlew` is git-ignored** (Flutter template), so a fresh clone or CI has no wrapper and `./gradlew` fails with exit 127. Run `flutter build apk --config-only` first; CI and `npm test` do.
- **A delete-on-read queue loses data when the consumer fails (2026-12-08).** `drainNotifications` removed entries as it returned them, so a throwing `ingestNotifications` lost the batch. Use two phases: `peekNotifications` (no delete), ingest, then `ackNotifications(ids)`. Ack each queued item by its own `NotificationMsg.id`, never the system key: apps reuse a key, and an ack by key deleted an update that was still unread (audit #46). Duplicates are safe because the engine dedupes. Also: the queue's lock must be process-wide (the listener and each Pigeon call build their own instance over one file) and writes go through a temp file and atomic rename.

## Process
- **`git stash` is shared across worktrees.** All worktrees of a repo share one stash list, so a stash and pop in one can apply to or take another's changes (this happened in milestone 2). Commit work in progress on the branch instead, and never `git stash` in a worktree setup.
- **Building features before Phase 0 approval.** The architecture must be reviewed first.
- **Skipping real-device testing.** Emulators do not reproduce OEM background restrictions or real SMS delivery.

## `flutter drive` on a phone uninstalls the app (2026-12-07)

- **Trap:** running an integration test with `flutter drive` (or `flutter test integration_test`) on a real phone uninstalls the app when it ends. Android deletes the app's data with it: the session, the local ledger, device-only pending people and settings. Files the test wrote into the app's cache or files dir vanish too.
- **Fix:** never run integration tests on a phone that holds real data. If you must, pass `--keep-app-running`, and send screenshots to the host with `integrationDriver(onScreenshot: ...)` instead of writing them on the device (`mobile/tool/screen_tour.sh`).

## Release builds rename what plugins read by reflection (2026-12-07)

- **Trap:** a plugin that hands native objects to Dart through Gson or reflection breaks only in release builds. `truecaller_sdk` 1.2.0 sends `TcOAuthData` as JSON keyed by Java field names; R8 renamed the fields, so Dart found no `authorizationCode`. One-tap got through the consent sheet, then failed before any request reached the backend.
- **Fix:** keep rules in `mobile/android/app/proguard-rules.pro` (`-keep class com.truecaller.android.sdk.** { *; }`). After adding such a plugin, test its flow on a release build and check `build/app/outputs/mapping/release/mapping.txt` for renamed members.

## `truecaller_sdk` 1.2.0 never answers some calls (2026-12-07)

- **Trap:** the plugin's Android handler never calls `result.success` for `initializeSDK`, `setLocale`, `setTheme`, `setCodeChallenge`, `setOAuthScopes` and `setOAuthState`. Awaiting any of them waits for ever: the Truecaller button never appeared, and the SIM number hint (checked after it) never filled in. Tests use a fake `SignInService`, so they cannot see it.
- **Fix:** call those without `await` (`unawaited`); Android runs platform calls in order, so the next call (`isOAuthFlowUsable`, `getAuthorizationCode`) sees them applied (`lib/app/platform_services.dart`). Re-check if the plugin is upgraded.

## The SMS inbox reads empty right after the grant (2026-12-07)

- **Trap:** the import started the moment the READ_SMS prompt returned "granted", before the activity resumed. On the owner's Samsung the SMS provider answered an empty cursor at that moment. The backfill took the empty first page as "inbox finished" and stored `smsBackfillDone`, so the import screen showed "Import finished, 0". The next resume ran a catch-up from id 0, which read all 9,098 messages, and every later catch-up replaced the shown totals with its own (usually zero) counts.
- **Fix:** an empty first backfill page (no low cursor yet) never marks the backfill done (`pipeline/history.dart`). The controller reads again after 0.5 s, 1 s and 2 s before it reports an empty result (`emptyReadRetriesProvider`). A run that follows a finished one adds to the shown totals and stays "finished" (`ImportController`).

## Adding an onboarding step shifts a stored index (2026-12-07)

- **Trap:** the current first-run step was stored as its enum index (one byte). Inserting `banks` after `sms` would resume a user mid-onboarding at the wrong screen after an update.
- **Fix:** the step is stored as its name in UTF-8 (`onboarding_flow.dart`). A one-byte value is a legacy index and is read through the old order (name, swipes, sms, shortcuts, notif, import). Never reorder or reuse a step name; the test `a legacy one-byte index still resumes` pins it.

## Deck sizing and period routes (2026-12-10)

- **Trap:** a host sized a `SwipeDeck` by the first card of the deck's own older list or a stale state, so the deck resized after the write instead of with the flight, or the next card drew at the fly-away offset.
- **Fix:** size by `controller.shownOf(items, itemKey)` on the list the host passes in, never by deck state, and rebuild on `onShownChanged`. At flight end the deck hides the answered card and rests the stack in the same frame.
- **Trap:** a period whose `toUtc` is "now" (not an IST midnight) turned into a route `to` that dropped part of the last day.
- **Fix:** `Routes.justPaidIn` rounds a part-day `to` up to the next IST day start; `periodOf` rejects missing, unreal and empty spans.

## A locked app still owes the payment alerts (2026-12-10)

The background read (`CatchUp.background()`) accepts Ready or Locked, but the live app engine reads through `ImportController` and `NotificationAccess.sync`, which used to accept Ready or Onboarding only. A locked app then read nothing and posted no alert (the headless engine hid it by mapping Locked to Ready). Both now accept Locked too; foreground callers stay gated by `CatchUp` and the unlocked screens, and nothing reads while signed out. A gate in one layer must match the gate of the layer above it. Likewise the Payment alerts switch shows off while RECEIVE_SMS is missing, because the app-open prompt asks only once.

## Smart ledger traps (2026-12-07)

- **Hyphenless senders.** About 2,400 of the owner's 3,600 bank SMS arrive from senders like `ADHDFCBKS` or `JDSLCBNKT` with no hyphen, and a hyphen-only gate dropped them silently. Accept the header (2 letters) plus code with or without hyphens, and look the code up with and without one trailing category letter. A hyphenless header needs at least 6 characters after the 2 letters (TRAI headers are 6), or a bare `HDFCBK` slips in. Numeric senders stay rejected. Gate fixtures cover both shapes in Dart and Kotlin.
- **Companion SMS.** Canara sends two SMS for one UPI payment: "An amount of INR X has been DEBITED to your account" (no reference, no payee) and the detailed "paid thru A/C ... UPI Ref ...". Treated alone they count the payment twice (126 pairs on the owner's phone). Templates with no reference and no payee are `companion: true` and merge into the detailed event (same bank, account suffix, amount, direction, 10 minutes), 1:1 only, so two real same-amount payments never collapse into one. This is the one allowed proximity merge in a channel (`ARCHITECTURE.md` §7).
- **The same account has masks of different length.** Canara prints one account as `XXX773` and `XX2773`. Compare account digits by suffix (one is a suffix of the other), never by equality or by a fixed last 4, in the companion merge, own-account detection and the bank-accounts list.
- **The engine `open` must not query the database.** The key is checked on the first query, and the app's bootstrap expects a wrong or lost key to fail there so it can run lost-key recovery (set the file aside, start fresh). A query inside `FincyEngine.open` (the old "classify if some row has no classification" check) failed before the probe and broke recovery. The check now runs lazily before the first read or write (`_ensureClassified`).
- **A person is not a brand.** Merchant hints match only at the start of the UPI local part on a boundary, and entries for common names or words are `ambiguous: true` (exact or with a business word only). A miss is cheaper than a stranger's payment read as a brand. Likewise the own-name rule never lets a middle name stand in for the surname, and needs two tokens of 3+ letters: "RAVI KUMAR" matches strangers, and a self-transfer wrongly drops real spend.
- **Engine-only checks miss app regressions.** A change to engine behaviour (a Task 11 change did this) can break app tests that the engine suite does not run. Run the full app suite after any engine change.
- **A sender outside the bank list is not a bank.** Billers, SIP registrars, card issuers' fintechs and shops send SMS with an account mask and "debited"/"received", and reading them as spend or income double-counts the real payment. A generic read from an unlisted sender is stored `needsReview` and counts only after "Looks right" (`pipeline/ingest.dart`, `classify_all.dart` `_ingestClassOf`). A bare 7+ digit `A/c No` is a consumer number, not a mask.
- **Do not search the directory per row.** `MerchantDirectory.match` scans every alias; with many P2P payees a per-row match, twice, made reclassify take about 1.3 s per 10k rows. `classifyAll` matches once per distinct (payee, UPI id) and passes the result on; `findTransfers` never pairs debits against all credits (sort by time, window).

## Scan to pay entry points (2026-12-08)

- **Flutter deep linking would also route `fincy://scan`.** With deep linking on (the default), the VIEW intent of the shortcut becomes Flutter's initial route, next to `consumeLaunchRoute`. It is off: `flutter_deeplinking_enabled` false on `MainActivity` and `FlutterDeepLinkingEnabled` false in `Info.plist`. The launch route is read once at a cold start (`startApp`, which opens the router on `/scan`, never on Home) and on every resume (`_FincyAppState`).
- **The router redirect is not a lock for notification taps.** A `push` behind the lock is redirected and its target is lost, and a sheet or dialog (no route) opens straight over the lock page. On a resume the tap can also arrive before `LockLifecycle` has locked. Send every tap target through `FincyApp._whenUnlocked`.
- **The scanner is the one route that opens behind the app lock.** `authRedirect` lets `/scan` through while `Locked`. Closing it while locked goes to the lock (`context.go`), never `pop`: a pop would reveal the screen under it (go_router does not re-run redirect on a pop), so `PopScope` covers system back too. Never add a link from the scanner to another screen.
- **The scan screen needs a camera boundary in tests.** `ScanCamera` is faked (`test/support/fake_scan_camera.dart`); the plugin glue `mobile_scanner_camera.dart` is covered against fake `MobileScannerPlatform` and `ImagePickerPlatform` classes (`mobile_scanner_camera_test.dart`).

## UPI apps invisible to Fincy (2026-12-08)

- **Trap:** the `<queries>` entry was `VIEW` with `scheme="upi"` only. UPI apps (GPay, Paytm, PhonePe, slice, BHIM) register for `upi://pay` (host `pay`), and a scheme-only query does not match a filter that requires a host, so Android 11+ hid every UPI app from Fincy. Scan to pay said "No UPI app found" on a phone with twelve of them. Separately, with several UPI apps and no default, `resolveActivity(MATCH_DEFAULT_ONLY)` returns null on Android 16 (the ResolverActivity is not a default handler).
- **Fix:** query `<data android:scheme="upi" android:host="pay"/>`, and find handlers with `queryIntentActivities` (`UpiResolution.of`), showing the chooser when there is no default. Check on a device with `adb shell dumpsys package queries`: Fincy must list the UPI apps under "queries via component".

## Coverage lcov and const widget constructors (2026-12-08)

- **Trap:** a test file that builds a widget with `const X()` and imports its file can zero the const constructor lines of every class in that file in the merged lcov, failing the 100% gate (four lines in `settings_extra_pages.dart`).
- **Fix:** test a Settings section through the router (`pumpFlow`, then `go(Routes.settingsOf(...))`) like the other settings tests, not by pumping the section directly.

## UPI intents from another app are refused (2026-12-08)

- **Trap:** a `upi://pay` intent that Fincy sends is refused by the UPI app for P2P payments and for payments to non-verified merchants (NPCI circular OC-76A, in force since 2024-04-01). The owner saw this on a device with several UPI apps. The hand-off cannot be fixed on Fincy's side.
- **Fix:** Fincy starts no payment (#92, #93). Scan to pay is switched off and Settle up is a manual record. Categories come only from sources that add no step to the payment (`docs/research/2026-12-08-payment-categorisation-strategy.md`).

## Widget tests hang on the real settled stream (2026-12-08)

`settledProvider` watches the engine's `watchSettled()`, whose values come from Drift queries that never complete inside `testWidgets`' fake-async zone. A widget test that builds screens with the real engine and no override therefore waits forever (it looked like 10-minute hangs, Flutter's default per-test timeout).

**Fix:** every test harness (`shell_harness.dart`, `flow_harness.dart`, `ProfileRig`, `pump_fincy`-style helpers) overrides `settledProvider` with `Stream.value(true)` unless the test passes its own; `startApp` takes `overrides` for the startup tests. New helpers must do the same. `npm test` and CI run `flutter test --timeout 60s`, but that limit is measured on the fake clock, so it does not catch a test blocked on real time. The second trap is closing the engine at the end of a test: Drift's `close()` waits for a query a disposed screen left on the fake clock, which can no longer advance inside `tester.runAsync`; `app_test.dart`'s `finish()` caps `engine.close()` at 2 s of real time for that reason.

## A migration step that creates a table with the current definition (2026-12-08)

- **Trap:** `m.createTable(txnClassification)` in the `from < 4` step creates the table with every column the code has today. A later step that adds a column to it (`from < 8`) then fails on a real upgrade from v3 or older with `duplicate column name`, and the `to = 4` migration test fails with "Schema does not match".
- **Fix:** a table that a later step alters is created in its old step from the SQL of the version it was introduced in (see the `from < 4` step in `database.dart`). A table no later step alters can use `createTable`. The `v1 to vN` migration test catches this.

## Google Sign-In 7.x: disconnect after a restart and the account-less client (2026-12-08)

- **Trap 1:** `GoogleSignIn.instance.disconnect()` on Android revokes only the accounts the plugin has cached in memory this run. After an app restart nothing is cached, so unlink revoked nothing and the error looked like success.
- **Fix 1:** `GoogleGmailAuthorizer.revoke` (Unlink screen only) first rebuilds the account with `attemptLightweightAuthentication()` (then the picker via `authenticate`), checks its address is the linked one, then `disconnect()`. If that cannot be confirmed, unlink still clears local state and the app tells the user to remove Fincy at myaccount.google.com/permissions. Never promise a revoke the app cannot confirm.
- **Trap 2:** `GoogleSignIn.instance.authorizationClient` has no account. With several Google accounts on the phone it can return null or a token for another mailbox, and a sync would read the wrong one.
- **Trap 3:** `attemptLightweightAuthentication()` on Android (google_sign_in_android 7.2.x) falls back to a bottom-sheet account picker when no account signs in silently. Called from a background path (sync on open or resume, the revoke in a wipe) it showed a picker on app open, again on every resume, and during a wipe it could list the previous user's accounts.
- **Fix 2 and 3:** background paths use only the account-less `authorizationForScopes` (never prompts) and check the token with Gmail `users/me/profile`: `emailAddress` must equal the linked address, case-insensitive, or the state is "Reconnect Gmail" and nothing is read (`GmailClient.opensMailbox`). A wipe revokes that token at `oauth2.googleapis.com/revoke` only when it opens the linked mailbox. `attemptLightweightAuthentication` and `authenticate` are for user taps only (Link, Reconnect, Unlink). In "Reconnect Gmail" a resume does not retry (`GmailSync.catchUpInBackground`).
- **Also:** `ensureGoogleSignIn` forgets a failed `initialize()`, so a later call retries; a 403 `accessNotConfigured` or `insufficientPermissions` is the `Unreachable` state, not a reconnect loop.

## User categories (#111)

- **Trap:** a user's category is stored in the same text columns as a built-in key (`custom:<uuid>`), so any code that checks "is this a known category" against `kCategories` drops it, and any share to the UPI registry would leak it.
- **Fix:** use `allCategories()` for lists, `categoryLabel`, `categoryIcon` and `categoryColor` for display, and pass every outgoing category through `registryCategory` (null for a custom one). The engine lower-cases category keys on write (`setCategory`, `upsertRule`, `setBudget`); ids are lower-case hex, so they survive.
- **Trap:** deleting a category must move its rules, pattern answers and budget too, or they point at a gone id; `budgets.category` is the primary key, so a clash with the target's own budget is resolved by keeping the target's (`insertOrIgnore`).

- **Trap:** a new built-in category can carry the name of one the user already made; the name check then refused every edit of theirs, even of its icon.
- **Fix:** the editor leaves the category's own current name out of the reserved names.

## A write from `runAsync` waits forever once the app is pumped (2026-12-09)

A widget test that calls `tester.runAsync(() => engine.ingest(...))` after `pumpApp` hangs for real time (`--timeout 60s` does not catch it: it is measured on the fake clock). The app's drift watch queries run in the test's fake zone; the write's transaction waits for the database lock that a fake-zone query holds, and that query only finishes when the fake clock is pumped, which `runAsync` does not do. A single write without a transaction (`setBudget`) gets through, so the trap shows only on some calls.

**Fix:** start the write without `runAsync` and pump until it completes (`_ingest` in `settled_gate_test.dart`). Use `runAsync` for engine writes only before the app is pumped.

## A total provider read with nobody listening never settles (2026-12-09)

Total providers await `untilSettled(ref)`, which waits on `ref.listen(settledProvider)` (#115). Riverpod 3 pauses a provider that no widget or container listens to, and a paused provider's `ref.listen` callbacks do not fire. So `container.read(budgetUsageProvider.future)` in a plain test (or any code that reads a total's `.future` without listening) hangs when the settled signal is not yet `true` at the first read. Screens are unaffected: they watch the provider.

**Fix:** listen first, like a screen: `container.listen(budgetUsageProvider, (_, _) {})`, then read `.future` (`budget_usage_month_test.dart`). App code reads totals with `ref.watch`, never a bare `.future` read.

## One group key, one category rule (2026-12-09)

- A payment's payee is its own name or UPI id, else the matched scan's (`payeeOf`). Top spends, recurring and the list filter must all key with `spendGroupKey` over those enriched fields, or "X · N payments" opens a different N. A new payee list uses `spendGroupKey` (app: `LedgerEntry.spendKey`), never raw `counterparty`.
- A payment's category is `RuleResolver.categoryOfRow`: its class, else the payee rule, else `other`. Do not write `cls?.category ?? defaultCategory` in a new query.
- A provider that reads engine streams (`watchPatterns`, `watchLinkSuggestions`) wraps them in `whileSettled` and watches `ledgerProvider`, so a read never shows half-read rows (#115). One-shot readers `await untilSettled(ref)`. `categoryQuestionsProvider` does not watch `ledgerProvider` (that built the list twice per write): it calls `invalidateSelf()` when `settledProvider` turns true.

## A count and the list it opens must share one predicate (2026-12-09)

Home "N unsure" counted one rule in the engine (`monthSummary`) while the list it opened used another (`showsUnsure` over all history), so the number and the rows disagreed (held guesses, confirmed rows, last month). Both now call `isShownUnsure` / `isShownNeedsReview` in `engine.dart` (`LedgerEntry.showsUnsure`, `showsNeedsReview`), and the Home links carry the month (`Routes.transactionsFiltered(from:, to:, unsureOnly:|needsReviewOnly:)`). Same for the Transactions month card: it counts the rows its amount sums (spend, or income on Received).

**Fix:** when adding a count that opens a list, put the rule in one function, call it from both sides, and test count == list length.

A stored count goes stale too. A confirmed or turned off pattern keeps its row when the detectors stop finding it, so `_refreshUndetected` (`classify_all.dart`) counts its payments again on every full classify. A card with no payments must not open a list: an empty `ids` means no filter, so it would show every transaction.

## `when` swaps settled content for a spinner during a re-read (2026-12-09)

A provider that awaits `untilSettled` (or watches `ledgerProvider`/`nowProvider`) rebuilds during a read and goes to `AsyncLoading` with the old value attached. Plain `.when(loading: ...)` shows the loading card then, so the Home month card became a "Loading your transactions" spinner for about 5 seconds after a pull, against #115. The settled-snapshot tests missed it because they only ingested rows (no rebuild).

**Fix:** render settled-gated async values with `whenKept` (`app/async_keep.dart`): previous data stays, loading shows only with no value yet. A test must invalidate `ledgerProvider` while unsettled and assert no `LoadingState` (`reread_keeps_content_test.dart`).

## A refresh that throws away a half-filled form (2026-12-24)

The settle-up page rendered its flow from `when(skipLoadingOnRefresh: false)`, so any splits push during settling swapped the flow for a spinner and lost the amount, parts and notes. A failed refresh lost them too.

**Fix:** a multi-step form holds the value it was built on once a fresh one arrived (`SettlePage._held`), takes newer values through `didUpdateWidget`, and says what changed. Choices made against the old value are asked again. A test must invalidate mid-flow, both with a good and a failing answer.

## Source label must follow channels; re-matched SMS must heal `inbox_id` (2026-12-09)

The transaction Source row showed "Bank SMS, read on this phone" for every non-manual payment, so an email or notification payment claimed an SMS that did not exist, and "View original SMS" stayed silently hidden. Separately, `inbox_id` was written only when an SMS event was first inserted, so an event stored without one (or under a reused id) kept it forever when the same SMS was read again.

**Fix:** derive the label from `LedgerEntry.channels` (`sourceLabel`); `sourceSmsOf` returns a ref for any SMS-channel event, id or not. `_duplicateOf` heals `inbox_id` on every SMS re-match. When a new ingest path matches an existing event, write the identifying columns it now knows.

## A failed Gmail backfill held the totals on every open (2026-12-09, #131)

- **Symptom:** after a full kill, Insights' Spending overview showed "Adding up this month" for 20-40 s on every open, while the hero total showed at once.
- **Cause:** `GmailSync._read` called `beginExternalRun()` for the 12-month backfill, which made `isSettled` false for the whole run even when it wrote nothing. On the phone the backfill never finished (`GmailQuotaStop` after the backoff, or one `GmailOffline` from a single message fetch), so `lastSync` was never saved and every open began the backfill again. Mail that parses to no payment is not stored, so each retry fetched the same ~180 messages.
- **Fix:** an external run holds the ledger only from its first written row (`FincyEngine._holdExternal`), as history runs do since #125. The backfill itself now finishes (#132): at most 8 requests in flight, retries on dropped connections and rate limits (1, 2, 4, 8 s), and non-payment mail ids kept in `seen_emails` so a retry skips them. When a run "holds the ledger", check that it holds it only while it changes rows, and check what happens when the run fails every time.

## Live inbox while open (2026-12-09, #134)

- The `content://sms` observer fires for every change: sent messages, drafts, OTPs, reads, deletes, several times per message. Debounce it (400 ms) and let the no-change check (`inboxTop()` against the cursors) or the gate drop the rest. Never read message text to decide.
- A Pigeon `FlutterApi` call must run on the platform (main) thread. The notification listener signals from its own thread, so every signal is posted to the main looper, and one posted just before `onPause` is dropped by a `live` flag.
- A failed `inboxTop()` query (null cursor) is an error, not an empty inbox: "empty" would read as "nothing new" and skip real SMS.
- A queued `requestRun()` must stop with `stop()` (epoch check): otherwise an account delete that stops the import can start a new read that inserts rows after the wipe.
- The fast classify tier settles new rows at once; patterns and groups catch up 3 s later. That timer dies with its process (a background read), so the owed pass is stored (`full_classify_pending`) and `flushClassify` runs it on the next open: never track owed work in memory alone. Anything that must be complete before the ledger reads settled (the end of a Gmail backfill, #131) runs the full classify.


## A new email template never reaches mail already read (2026-12-09)

- **Symptom:** slice credit-card UPI mails ("₹146 spent on your slice credit card xx… via UPI … To NAME RRN …") never became rows, even after "Re-read messages". Other slice mails (debits from the slice account) did.
- **Cause:** no email template matched the card wording, so each mail was stored as an `unknown` source event. `knownEmailIds` counted every email source event as read for good, and a catch-up only lists mail since the last sync, so a later template could not reach those mails.
- **Fix:** `slice_email_card_upi_spent`, bundle v4. Only a `parsed` email event is known for good; `unknown`, `rejected` and no-payment mail are kept in `seen_emails` with the bundle version, so a newer bundle fetches them again and upgrades the stored event in place. `GmailSync` lists the whole 12-month window once per new bundle (`emailNeedsRescan`, cursor `emailBundleScanned`).

## slice emails lost the payee when the layout moved (2026-12-13)

- **Symptom:** slice payments from Gmail showed "UPI payment · slice" with no payee.
- **Cause:** the three slice email templates only matched `To NAME RRN ref`; any other layout (`To:` and `UPI ID:` on separate lines, `Paid to`, `Beneficiary`, a date or `Ref No` after the name) fell to the generic reader, which has no payee for it. The real layout was never seen, so the fix is tolerant, not exact.
- **Fix:** bundle v7. The name ends at a newline, a double space, `UPI ID`, `RRN`, `Ref`, `UTR`, `Transaction`, `on <date>` or a date; the reference is optional. Gmail HTML is flattened to one line (`htmlToText`), text/plain keeps newlines: write fixtures for both. A lazy `.+?` payee also reads footers ("To talk to us"), so keep the name starting with a letter and not a UPI id. A zero-width optional group `(?:(?=...(?<ref>..)))?` drops its capture in Dart; use `(?:(?=...)|)`.

## An HDFC NEFT credit SMS read as balance-only (2026-12-11)

- **Symptom:** "INR 93,089.00 deposited in HDFC Bank A/c XX1234 on 02-DEC-26 for NEFT Cr-IFSC-PAYER-BENEFICIARY-ACCT.Avl bal INR ..." became `NonFinancial(balanceOnly)` (`other` without the balance tail), so the credit existed only from the Gmail alert, with no payer name.
- **Cause:** two money-verb lists disagreed. The SMS gate (`transactionVerb`) had no "deposited", although `safety.dart` knew it, so the SMS was dropped before any template or the generic reader ran, and "Avl bal" made it look balance-only.
- **Fix:** `hdfc_neft_credit` (NEFT, IMPS and RTGS; IMPS and RTGS assumed to share the shape), and one vocabulary in the bundle (`classifier.creditWords` / `debitWords`) shared by the gate, `verbDirection` and the generic reader. A bank SMS with a money word and an amount that is not just the balance now reaches the templates, then the generic reader (an unsure row). Balance-only means the balance is the only amount. `Cr` and `Dr` count as words, but `Rs 1 Cr` (crore) and "Credit card" do not. Bundle v5. Add a corpus fixture (`test/fixtures/sms_corpus.json`) before changing a wording rule. A wider gate must be paired with notices that are not payments: OTP texts that quote an amount, mandates, upcoming autopay, statements, limits, rejected or cancelled attempts. They stay out through `otp` and the generic reader's `_unsure` list. A generic SMS and the bank's own alert for one payment join into one row (`_genericTwin`, either order).

## Past participles that read as money moved, and joins on a guess (2026-12-11)

- **Symptom:** the generic reader counted failures and notices as payments ("cheque deposited ... has been returned", "payment sent to RAVI was rejected", "UPI mandate ... received", "mandate request ... has been sent"), and `_genericTwin` merged two different ₹100 payments into one row (a generic "paid to SURESH" into the alert "to ravi.k@okbank"; "Dr Ravi" and "Dr Suresh" shared "dr").
- **Cause:** a "money already moved" list held words like sent, paid, received, deposited and transferred, which also describe the payment that then failed. The join treated "no conflict" as "same payment".
- **Fix:** only ledger verbs (`debited`, `credited`, `deducted`, `executed`, bundle `completedWords`) exempt a notice (mandate, statement, "will be processed/refunded"); a failure word stops the reading unless it is a refund credit, or a ledger verb reports the payment and the failure is not stated of it ("has been returned", "was rejected", "returned unpaid" always stop it). A fee for someone else's failure ("returned cheque charges", "dishonoured cheque") is not a failure. The join needs positive evidence (same reference, same payee or name in the UPI handle, or a bare thank-you); otherwise the generic row is held in review. A generic reading counts only when clear (#166). Two more traps from the same work: a held guess must not be a cross-channel candidate next to a real row (the email then saw two candidates and was counted on its own), and a counted generic needs a real payee: "by you", "for dispute", "at 10:10:10 IST" and "at axisbank.com" are not names. Add the shape to `sms_corpus.json` and a join test to `cross_channel_test.dart` first.

## Self-transfers to your own name count as spend while the profile is missing (2026-12-09)

- **Symptom:** a ₹10,000 UPI from HDFC to "DEEPANSHU TYAGI" (an account Fincy does not read) showed as spend, in a debug build with no backend.
- **Cause:** the own-name rule (#86) needs the user's name, which came only from `GET /v1/me` and was kept in memory. With no profile (offline, backend down, or before `/v1/me` answers) every own-name payment without a matching credit counted as spend.
- **Fix:** the last known name is saved in the key store (`user_name`) and used when the profile and sign-in names are empty; an explicit sign-out or account delete empties it.

## Question key: `payeeKeyOf`, never `spendGroupKey` (2026-12-10)

A Just paid question groups payments by payee, and its "Always" answer is a rule. A rule matches the normalised UPI ID first, then the normalised payee name. `spendGroupKey` (Top spends) prefers the merchant and the name and does not collapse spaces, so a question keyed with it can name a group the rule does not match, and answering would not clear the card.

**Fix:** key the question with `payeeKeyOf`, from the stored row's own payee fields (what `RuleResolver` sees), never from a scan-supplied payee. A payment with no payee gets `txn:<id>` and no `rulePattern`; it can only be answered "Just this payment". The display label may still use the scan payee.

## Drift watches share a stream by SQL text, `readsFrom` is ignored (2026-12-10)

- **Symptom:** "Later" on a Just paid card did not refresh Home. A snooze or a custom-category change never re-emitted `watchCategoryQuestions`.
- **Cause:** drift keys a `customSelect(...).watch()` stream by its SQL and variables only. Every watch used `customSelect('SELECT 1')`, so whichever subscribed first (`watchSettled`, tables `transactions` and `txn_classification`) decided which tables trigger a refresh for all of them.
- **Fix:** every `customSelect` watch has its own SQL text (`SELECT 1 AS settled`, `... AS ledger`, `... AS category_questions`, `... AS link_suggestions`). A new watch must too. Engine test: subscribe `watchSettled` first, then write a snooze.

## A sheet's future completes before its close animation (2026-12-10)

`showModalBottomSheet` (and `showFincyBottomSheet`) resolves when the route is popped, while the sheet still slides down for `FincyDurations.sheetClose`. Anything that starts motion behind it (a card flying off after a category pick) runs under the closing sheet. **Fix:** `await sheetClosed(reduced: ...)` after the sheet returns; read the reduced-motion flag before opening the sheet (no `BuildContext` after an await).

## A fast-out curve from rest makes a flight invisible (2026-12-10)

`FincyCurves.emphasized` over 320 ms to 1.4x width puts a card off screen in about 3 frames. After a drag that is fine (the card already travelled under the finger); from a button it looks like the card vanished. **Fix:** a flight from (near) rest uses `SwipeTokens.restFlightCurve` / `restFlight`, and the preview ramps with the travel. Test: the card stays on screen for 4 frames of 16 ms, then leaves.

## A deck that rebuilds its cards every frame is choppy (2026-12-11)

- **Trap:** `SwipeDeck` called `setState` on every drag event and flight frame, so `cardBuilder` ran for the top and behind card each frame (66 `QuestionCard` builds and 62 content layouts in one 31-frame Yes flight). The host's `AnimatedContainer` height also re-ran the deck's `LayoutBuilder` (and so every card) each frame. A flight that ignored the release velocity restarted with a fast-out curve, and the spring-back bounce curve moved the card about 50 dp in its first frame.
- **Fix:** the card position is a `ValueNotifier`; only the transforms and previews listen (`AnimatedBuilder`), and the card is the cached `child` inside a `RepaintBoundary`. The deck height animates in `DeckHeight` (`lib/widgets/deck_height.dart`): the deck is laid out at the final height and only a clipping box changes size. A fling continues at the release velocity on a `FlightCurve` (`lib/app/theme/flight_curve.dart`, a Hermite curve that starts at the release speed and ends at rest; the flight is kept within `SwipeTokens.minFlight`/`maxFlight`); a slow release or a button eases in; the spring-back is a critically damped `SpringSimulation` that carries the release velocity, capped at sqrt(stiffness) times the distance so it never crosses rest, on an unbounded controller (a bounded one clamps and holds). Tests: `test/features/sorting/deck_smooth_test.dart`, `test/widgets/swipe_deck_test.dart` ("smooth motion"), `test/widgets/deck_height_test.dart`. Never put per-frame state in a deck host's `setState`.

## A leaving or flipping card must keep its own size when the deck height retargets (2026-12-11)

- **Trap:** `DeckHeight` lays the deck out at the final height, and the deck's `Stack(fit: expand)` forces every card to it. The answered card jumped to the next card's height on flight frame 0 (152 dp to 252 dp in a probe), and a Change flip snapped to the other face's height. Moving only the clip box does not help: the card itself resizes.
- **Fix:** the deck reads `DeckHeight.lagOf` (shown minus target height). A resting card is as tall as the card area plus the lag, so it follows the box in step (the card's content scrolls in a `SingleChildScrollView`, so it is not laid out again); the card in flight is held at the height it had when its flight began (`_restHeight`, an `OverflowBox` at the top) and the box clips it. Tests: `deck_smooth_test.dart` ("keeps its size from flight frame 0", "a flip grows/shrinks the card gently"). A new deck host or card type must keep this: never size a card by the deck's final height alone.

## A deck host must rebuild on `onShownChanged` and build both cards in full (2026-12-11)

- **Trap:** a host that built only `open.first` in full (the card behind was an empty surface) showed an empty next card for the whole flight, until the answer's DB write let the host rebuild. Full view, Today Full view and the linked review did this; Home did not, because it has `onShownChanged`.
- **Fix:** pass `onShownChanged: () => setState(() {})` and build the leaving card and `controller.shownOf(open, key)` in full. Tests: per host, the next card shows its content on the frame the flight starts and through it (`just_paid_page_test.dart`, `today_page_test.dart`, `linked_review_test.dart`). Both cards now exist during a flight, so a test that taps a key (`pill-yes`) must pick the top card (`.last`).

## A size animation that jumps, kinks or overshoots (2026-12-11)

- **Front-loaded curve from rest, first-frame jump.** `DeckHeight` ran `FincyCurves.emphasized` (Cubic .05, .7, .1, 1) over 320 ms from 0 on every change: a flip moved the card 224 to 295 dp in the first 16 ms frame (51% of the change), a Yes flight 272 to 337 dp. It reads as a snap, then a crawl.
- **Restart from zero on retarget, a kink.** A new target mid-move ran `_move.forward(from: 0)`: the speed dropped to 0 and the curve jumped again (moving +6 dp a frame, then -58 dp the next).
- **Guess, then correct (overshoot).** The Home decks sized the deck to the cap (430 dp) while the card's back face was not measured yet; the back is only built at the flip's edge, so a flip grew toward the cap and then shrank to the real height (224 to 376 to 363 dp; with the hint row removed, 224 to 422 to 363 dp).
- **Folding extra room into the content's height.** With the hint row opening inside the same lag, a resting card shrank by the row and grew back.
- **Fix:** `DeckHeight` moves on a critically damped `SpringSimulation` (`FincySprings.sizeStiffness` 400, `sizeSettle`, through `springTo`) on unbounded controllers; a retarget starts from the current height and `velocity`. `height: null` holds the current height until the card reports (first known height shows at once, nothing before); `footer` (the hint room) is its own spring and not in `DeckLag`. `QuestionCard` uses `FlipCard(keepHidden: true)`, so both faces are measured before any flip. Now: flip 224.0, 229.8, 242.8, 258.7 ... 363.0 (4% first frame, one way, no overshoot); retarget +16.6, +7.7, -2.5, -7.9 dp per frame. Tests: `deck_smooth_test.dart` (flip grows/shrinks, Yes flight: no frame over a fifth of the change, one way, never past the end), `deck_height_test.dart` (retarget keeps speed, unknown height holds, footer keeps the cards' size).
- **A section that returns `SizedBox.shrink()` when its data empties** (the last Today card answered, a dismissed nudge) vanishes in one frame and the page below jumps up by its height. **Fix:** wrap it in `Reveal` (content or null); never wrap a self-sizing deck in `AnimatedSize` (it restarts its curve on every frame of the deck's own spring). Tests: `reveal_test.dart`, `today_section_test.dart` ("closes smoothly").
- **Loading is not empty.** Treating `value == null` (a provider loading) as "no data" makes a section close and reopen on every reload or family-key change (the warning line on a month change) and grow in on every Home open. Pass `Reveal(loading: ...)`.
- **State left behind by a section that closed.** A blocked-swipe hint showing when the last card went left the host's `_hint` true (the deck's timer was cancelled on dispose), so the next card came back with an empty 48 dp row. Hosts reset `_hint` when their list empties; `SwipeDeck` also reports false after the frame it is disposed in (hosts check `mounted`).
- **A `late` field with an initializer reads the widget when it is first touched, not when the state is built.** `late bool _loaded = !widget.loading;` first read in `didUpdateWidget` saw the new widget, so the first data grew in instead of showing at once (and an `AnimationController` created lazily in `dispose` crashed). Initialise state from the first widget in `initState`.
- **Toggling `TickerMode` or `ExcludeFocus` lays content out.** Dependents rebuild, and content under a `SingleChildScrollView` (no relayout boundary) lays out again: a flip laid out both faces' content at its edge, mid-motion. `FlipCard` keeps tickers on (`maintainAnimation`) and drops focus by hand. Accepted cost: the offstage face's shell (card box and scroll viewport, not its content) still lays out on each frame the deck's lag resizes the card.
- **Also:** a drag repainted all of Home every frame (no `RepaintBoundary` between the deck's transforms and the scroll view), and a deck resize re-painted every Home section (hero, calendar with its glow shadow, linked row). Fixed with layers (`UI_RULES.md` §5 "Motion that moves or resizes").

## `AnimationBehavior.preserve` under reduced motion (2026-12-10)

A normal `AnimationController` runs about 20 times faster under reduced motion, so a fade or flight that is the only feedback is swallowed. `SwipeDeck` uses `preserve` on purpose; it must only run when something was answered. A second tap during that run must be ignored (the busy card takes no touches), or it overwrites the pending pick.

## A replacing snack mounts before the old one disposes (2026-12-10)

- **Symptom:** after two snacks in a row of equal height (Full view, answer after answer), `fincySnackClearance` stayed 0 and the next snack covered the pinned pills.
- **Cause:** `showFincySnack` replaces the showing snack, and the new snack mounts (and publishes its height) before the old one's `dispose` releases. The release compared by value, so an equal height looked like "mine" and zeroed it.
- **Fix:** release by ownership: the last publisher is the owner (`_clearanceOwner`) and only it may clear. The snack also re-publishes whenever its height changes (`MeasureHeight`), not once in `initState`.
- **Rule:** any shared "current one" slot that a replacement can write before the old one disposes is released by identity, never by value.

## A Scaffold bottom-bar stand-in animates under reduced motion (2026-12-10)

- **Trap:** giving the inner `Scaffold` of `FincyScaffold` `extendBody` plus an empty `bottomNavigationBar` (to lift snacks above the floating nav) left one ticker running a frame after a tab tap, and made a tab body's `MediaQuery.padding.bottom` include the nav (double padding for a padding-less `ListView` or `SafeArea`).
- **Fix:** no stand-in. `FincyScaffold` publishes the nav height in `FincySnackLift`; `showFincySnack` pads its card by it. The body's `MediaQuery.padding` stays untouched.

## Pinned bottom bars sit in `FincyBottomBar` (2026-12-10)

- **Trap:** a snack floats `snackGap` above the bottom, so it covers any pinned bottom button (Change category, Save, Club) unless the bar makes room.
- **Fix:** wrap the pinned bar in `FincyBottomBar` (`fincy_snack.dart`); it rises by `fincySnackClearance` (animated, instant under reduced motion). Never pad by the clearance in a screen. A bar with its own surface wraps the content inside the surface.

## Payment alerts traps (2026-12-10, #143-#147)

- **One ingesting engine at a time.** The app, the background `ReadWorker` and the popup can each open the ledger file. Ingest only while holding the ingest lease (`acquireIngestLease`, `releaseIngestLease`). The lease is keyed by owner (one per engine host, `LeaseOwnerSlot` for the app engine): a release by a non-holder, or a second release, is a no-op, so a crashed or destroyed engine cannot free another engine's lease. Retire the app engine's owner on `cleanUpFlutterEngine`, and the worker retires the headless owner after it destroys that engine. Retire, do not just release: a release does nothing for an acquire that is still waiting, which then took the lease for a dead engine and blocked every later read until the process died (audit #49). WAL and `busy_timeout=5000` only let engines open the file; they do not make two ingesters safe.
- **One leased read per engine, and the native wait is off the main thread.** The holder's `releaseIngestLease` needs the platform thread, so a waiter that blocks that thread deadlocks until its 15 s timeout. Dart serialises `CatchUp._leased` per engine (a queued ask of the same kind joins), and Kotlin waits on a background executor and answers on the main thread. A background engine also runs for a `Locked` app.
- **`ReadAgain` is memory only.** A worker in a fresh process has no flag, so `ReadLoop` always runs one round (a read is idempotent under the lease) and then loops while `ReadAgain.consume()`.
- **Gate background work on the system notification permission too.** `SmsReceiver` and the listener kick only when `AlertsSwitch.mayRead`: the switch is on, `areNotificationsEnabled()`, and the `payment_alerts` channel is not blocked (`IMPORTANCE_NONE`). Blocking one channel leaves `areNotificationsEnabled()` true.
- **Notification ids collide.** A child's id is the ledger id; the worker's foreground notification is 7001. Post and cancel children with tag `pay`.
- **A payment handled inside the app must resync the alerts.** `ImportLifecycle` listens to `todayPaymentsProvider` and runs a debounced `sync()`; the engine's `upsertRule(handledTxnId)` marks every same-payee today payment `sorted`, and `clearCategory` clears only a `sorted` mark.
- **Sign-out and data wipe stop the alerts.** `wipeLocalData` switches them off natively, cancels them, empties the flags (the key store cannot delete a key; empty means never chosen) and holds the ingest lease across the wipe.
- **The ingest lease does not keep a long read out of a wipe.** `wipeLocalData` waits only 5 s for it, and a background read can run for a minute with a container that still says Ready. A wipe first calls `blockLedgerWrites` (`app/ledger_writes.dart`); every read takes `ledgerWriteGuard` when it starts and asks it before each write (SMS page, notification batch, Gmail page); a sign-in allows writes again. A new ingest path must do the same.
- **Pending people are written by two engines.** Re-read the store before each write (`PendingNotifier._current`) and refresh on `ledgerChanged`; a write built on in-memory state loses the other engine's people. Background and popup engines never wipe pending people (`allowFreshStart`).
- **Drift transactions begin deferred (not IMMEDIATE).** The two-engine rule above is only partly met: `busy_timeout=5000` covers a write that is the first statement, but a transaction that reads first and then writes can fail at once with `SQLITE_BUSY` when the other connection committed in between. Drift has no cheap per-transaction IMMEDIATE option here; the lease keeps ingest to one engine, and the popup's writes are short. Not changed; revisit if a popup save is seen to fail.
- **"Today" is the IST date, never UTC and never the phone's zone.** `isTodayPayment` and `watchCategoryQuestions` compare the payment's IST day with the IST day of `now`. At IST midnight a today payment leaves the Today list and joins Just paid (#146), so anything that shows "today" must refresh then (the clock refresh in `import_lifecycle.dart`). Tests must pass `now`, and never use a payment 0 days ago against the real clock.
- **`notifyExternalWrite()` after another engine wrote.** Drift cannot see a write made on another connection, so streams never re-emit. When the popup or the headless engine writes, the other engine calls `notifyExternalWrite()` (the host sends `ledgerChanged` after `ledgerChangedElsewhere`). Handle `ledgerChanged` as idempotent: the caller's own engine can get its echo.
- **Never re-post a notified payment.** `alertPlan` puts a payment in `newIds` only when `payment_prompts.notified_at` is null. Mark it with `markNotified` only after the native post succeeded; a failed post leaves it in `newIds`, and a failed cancel leaves it in `clear`. A re-post after each sync would buzz the phone again.
- **`APPEND_OR_REPLACE` plus the `ReadAgain` flag never lose a kick.** `KEEP` drops a kick that arrives while a read runs, and `isActive()` or a blocking `get()` is racy. `kickRead` always sets `ReadAgain` and enqueues with `APPEND_OR_REPLACE`; the worker loops `while (ReadAgain.consume())`. One kick landing after the last `consume()` but before the worker ends waits for the next kick or app open (known, accepted).
- **A timed-out round must not leave a waiter armed.** `ReadSignal.done()` completes only an armed waiter and is disarmed after completion or timeout, so a late `backgroundReadDone` from an old round cannot end the next one.
- **`setCategory` marks the payment handled for any date**, so every manual categorise adds a `payment_prompts` row. It is harmless (filtered by `isTodayPayment`) but the table grows.
- **A split save must not fail on `markHandled`.** The split is already saved; the `markHandled` call has its own try and catch and `onDone` always runs.
- **Popup and background engines never fresh-start.** `bootstrap` and `openContainer` take `allowFreshStart` (default true, app only). `fincyPopupMain` and `runBackgroundEntry` pass false: a missing key, a missing DB file or a key that does not open it throws `FreshStartRefused` before any key write, and the file is never set aside. A secondary engine that created keys or a new DB would orphan the user's ledger.
- **A failed key-store read is not a missing device id.** The server ties refresh tokens to the id, so replacing it signs the user out. `DeviceId.get` throws (`ApiException.storage` in `ApiClient`) and reads again next call; only an absent or empty entry makes a new id.
- **A launch route the old code dropped.** `consumeScanLaunch` ignored every route except `/scan`, so a notification body tap never navigated. `consumeLaunch` now accepts `/txn/<digits>` and `/paywall` too, and runs on the first frame and on every resume (iOS cold start races the first frame). Both allowlists (Kotlin `LaunchRouteStore.accepts`, Dart `consumeLaunch`) must list every route a notification posts: the balance-check alert posted `/balance-checks` to neither, so its tap only opened the app (audit #34).
- **`FlutterActivity` cannot host `local_auth`.** `PopupActivity` is a `FlutterFragmentActivity`. An engine you provide yourself is not destroyed for you: destroy it in `onDestroy`.
- **`noHistory` kills a form that opens a picker.** The system finishes a `noHistory` activity as soon as the contact or photo picker covers it, so the split is lost. `PopupActivity` closes itself in `onStop` instead, except while a result is awaited (`PopupLeave`, set in `startActivityForResult`; a plain `startActivity` passes there too, with a negative request code).
- **`SMS_RECEIVED` can arrive before the SMS is in the inbox.** The default SMS app writes it in its own time, so a read started by the broadcast finds nothing and the payment waits for the next read. `ReadWorker` waits for the row first (`ArrivingSms`, 5 s at most).
- **The Settings switch shows the stored flag AND the OS permission.** If the user revokes notifications in system settings, the row must show off, and re-granting shows it on again, without a toggle. Refresh `osNotificationsGrantedProvider` on resume. `applyNative` sends the same pair (flag and OS permission), not `RECEIVE_SMS`.

## Background Gmail kick traps (2026-12-10, #159)

- **Unique work appended on every kick turns a burst into N reads.** Enqueueing a worker per kick with `APPEND` queues one read per mail. Coalesce with an owed flag (`ReadAgain`): a kick sets it, a worker with nothing owed runs 0 rounds (except the first worker in a cold process), so a burst is one read plus at most one follow-up.
- **An owed flag consumed before a round must be restored if the round throws or is cancelled.** Otherwise the kick that arrived is lost and its mail waits for the next unrelated kick. Re-set the flag in the failure and cancellation paths.
- **A background run must be bounded under `ReadWorker`'s 60 s timeout.** Use an overall budget (Gmail poll: 30 s, saves no progress on timeout) and a per-request timeout (`gmailRequestTimeout`, 15 s), or one hung request makes the worker time out and the run is killed with work half done. A silent token also needs its own timeout (10 s).

## Learned words must come from the user's choices only (2026-12-11)

A word learned from stored rows that include `learned` ones feeds itself: undoing the user's choices would leave the word alive. `learnWords` reads only `userTxn`/`userRule` verdicts. `classifyAll` takes them from this run's inputs (a decision just written is not in the stored rows yet, so reading the stored rows would lag a run), and the fast tier `classifyNew` takes them from the stored rows by one query. Both tiers must pass `learned` and `customNames` to `classify`, or a payment sorts differently by tier until the full pass.

## A rescan does not refresh the facts of already-parsed events (2026-12-11)

- **Trap:** a rescan reads each message again, but a message whose event is already `parsed` is a duplicate: `ingest` returns before `_recordTransaction`, so a fact added to the parser later (such as `credit_hint`) never reaches the stored rows.
- **Fix:** in the `Parsed` case of `_ingest`, a rescan duplicate calls `_fillHintOfDuplicate`, which finds the event's rows through `txn_events` and sets the hint only where it is null. Every path that merges a message into a row (new row, reference link, companion merge, cross-channel) calls `fillCreditHint(db, txnId, facts)`. A new derived fact needs the same two hooks, and a test that rescans an old row.

- **Gate patterns compile on Android with ICU, not Dart (2026-12-11).** The OTP patterns travel to Kotlin (`applyGatePolicy`) and `java.util.regex` on Android is ICU, which refuses a lookbehind of unbounded length (`(?<!share\s+...)`). Dart and desktop Java accept it, so every test passed and the phone failed every import and rescan with `bad-gate-policy` ("Couldn't check new messages"). Fix: bound repeats inside lookbehinds (`\s{1,3}`); `gate_policy_test` now fails on any unbounded lookbehind in a wire pattern.

- **A newer bundle improves only what is re-read on purpose (2026-12-23).** A rescan now also refreshes a generic reading's direction, account, payee and bank name (`_refreshGuess`), only for a payment of that one message that the user has not touched (`isUntouchedSingle`). The row keeps its id; a twin of the same amount in the window holds it in review.
- **Listing a bank can change a stored sender code (2026-12-23).** An unlisted sender is fingerprinted under its raw code (`SIBSMSS` for a header with no hyphen), a listed one under the table's (`SIBSMS`). `ingest` checks both, or the same SMS becomes a second event.

## Reading a two-sided bank message (2026-12-23)

- "Your a/c debited and a/c Y credited" names both directions. The first-named own account decides; "your" on the second side, or "self transfer", leaves it unsure.
- "received" is a credit word, so "call if cash not received" turned an ATM debit into unknown. Footers carry direction words: test a wording with its whole footer.
- "credited to beneficiary A/c" confirms the other side of a transfer already debited. It is never income.
- A mini statement lists dated DR lines; it is not a payment.

## Three rules for reading and re-reading a message (2026-12-23)

- **A "no payment" rule never beats a finished movement of the user's own account.** Footers quote offers, warnings, mini statements and due dates under a real payment. A rule counts only when no completed debit or credit of an account or card stands before its phrase (`_noMovement`, the reminder check).
- **A rescan never deletes or flips a counted row on a newer bundle's word.** No payment now, or the other direction: hold it in review. The one delete left is a message that quotes only a limit or a balance.
- **A two-sided sentence is decided only by the user's own account.** "a/c X" or "your a/c" may decide; "RAMESH a/c", "a/c of NAME" or a payee may not. "your" on both sides stays unknown.

## Same amount in the window is not always the same payment (2026-12-11)

- **Trap:** cross-channel matching (#103) used to look only at amount, direction, bank, account and time, so a "paid to ZOMATO" SMS merged into an email-only SWIGGY row of the same amount: one row, one spend, a lost payment.
- **Fix:** a candidate whose payee confidently conflicts is no fit (`PayeeBook.conflict`). Every rule only narrows conflicts, because refusing a merge counts one payment twice. Banks and emails spell one payee differently ("BUNDL TECHNOLOGIES" and "Swiggy"). Intermediaries (Amazon Pay, Google Play, CRED, Freecharge, MobiKwik, bill pay) are flagged `intermediary` in `merchants.json`: the SMS names the wallet, the email the biller. Families use `parent` ("Instamart" is Swiggy's, "District" is Zomato's), so a UPI handle for Swiggy and an "Instamart" name are one payment. Person names compare as word sets ("SHARMA RAHUL" is "Rahul Sharma"; "MOHD" is "Mohammed"). A notification app's contact name ("Ramesh") can differ from the bank's ("SUNITA DEVI"), so notifications never trigger the person rule. A name is person-like only with a known given name and no shop or company word, so two unknown shop spellings never conflict. The generic reader also skips the user's own VPA ("from your VPA x@y").

## A swipe on a payment notification (#169, #170, 2026-12-11)

- **Receipt times lie on a cold start.** Broadcasts to a manifest receiver arrive one at a time, so a slow first receiver (process starting, WorkManager storing) pushes the next swipe of a group more than the hold away, and both looked single. `PendingSwipes.record` stamps the end of each receiver, and `SwipeJudge` measures the gap from that end to the next start. The judging also waits the hold from that end.

- **Trap:** a group swipe (or "clear all") sends a delete intent for every child at once. Treating each as a yes would confirm payments the user never looked at.
- **Fix:** `SwipeJudge` judges each swipe `SWIPE_HOLD_MS` (0.5 s, #172) after it and drops any swipe with another within that time; decided swipes stay as neighbours (pruned after twice the hold), so a late receiver still sees the group. A swipe also counts only while unlocked and more than a minute before the notification clears itself (the clear-time guard: a timeout is not a swipe).
- **Request codes:** each notification's PendingIntents use `txnId*5+slot`, so two actions or the delete intent never share a request code and replace each other.
- **Serial delivery:** Android hands broadcasts to a manifest receiver one at a time and waits for `finish()`, so a `goAsync` hold (sleep, then judge) never sees a parallel neighbour: every swipe of a group would be accepted. The receiver only records the swipe (`PendingSwipes.add`) and finishes; `SwipeSettleWorker` (unique `fincy-swipe-settle`, `REPLACE`, delay hold + 200 ms) judges later, when the whole group is recorded. Never judge neighbours inside a receiver.
- **Upgrade day:** an old `txnId*4+slot` PendingIntent can collide with a new `txnId*5+slot` one. `FLAG_UPDATE_CURRENT` then overwrites that old notification's extras. Rare, and harmless once the day's notifications clear at midnight.

## An engine from `provideFlutterEngine` is still destroyed by its fragment (2026-12-11)

- **Trap:** `PopupActivity` gave its own spawned engine to the FlutterFragmentActivity, then called `engine.destroy()` in `onDestroy`. The fragment builds with the new-engine arguments, whose `destroyEngineWithFragment` defaults to `true`, so it already destroyed the engine in `super.onDestroy()`. The second destroy threw "FlutterJNI is not attached to native" and crashed on every close.
- **Fix:** never destroy such an engine unconditionally. `DestroyOnce` is marked from the engine's `onEngineWillDestroy` listener, and the activity destroys only if it is not set. Keep a direct `destroy()` only where the engine never reached the fragment (the attach-failure path).

## Splits full (2026-12-12, #177-#180)

- **The share is a decision, not a stored total.** The user's share of a split is the `splitShare` user decision (`<mySharePaise>:<splitId>`) on the payment, and `effectiveAmountPaise` comes from it. Never copy the share into a column that nothing relinks.
- **A split amount is not always the payment amount.** The drawer lets the user split only part of a payment (₹3,000 of a ₹5,000 bill). The payment then counts the share plus the part that was not split (`splitCountedPaise`), never the share alone, or the month, budgets and Insights lose the unsplit part. `setSplitShare` takes the split's amount for this; a caller that leaves it out gets the old whole-payment reading. `LedgerEntry.myShare` stays the share of the split and `LedgerEntry.amount` is what the payment counts (2026-12-12). The share can be above the payment (part of the split was paid in cash): never refuse or clamp it on write, only the counted amount is capped, or `linkShare` swallows the refusal and the payment keeps a stale link (2026-12-23).
- **Reads finish out of order, and most edits are not yours.** A slow read of a split must not write an older share over a newer one: `linkShare` drops an answer whose `updatedAt` is older than one already applied (a delete always applies). And a push that is never opened changes nothing, so the app reads the splits behind the latest 50 linked payments again on open and resume (`PushService.refreshShares`, at most every 15 minutes).
- **An edit or delete must relink the share.** Editing a split changes the share, changing the payer to someone else clears it, deleting the split clears it. If only the create path writes it, a payment keeps a stale amount in the month, budgets and Insights.
- **`monthSummary`, `budgetUsage` and `summarizePeriod` must use the effective amount.** One that sums the raw amount makes the row, the page, Home and Insights disagree.
- **No select-all invites.** Invites go to one person the user picked, and the user sends the message. Never read the whole address book, never upload a list of numbers, and never send a non-user's number to the server except the transient lookup. Both stores prohibit it (`GOOGLE_PLAY_COMPLIANCE.md` section 3.3).
- **A number must not reach a log.** `POST /v1/people/lookup` bodies are never logged and a test spies on every console method. Any request logger added later must skip this route.
- **A photo read answers 404, not 403, and a member who left reads nothing.** A file route that checks only the uploader or the group id leaks to people who left.
- **Delete storage after the commit.** A blob removed inside the transaction can leave a row pointing at nothing if it rolls back. Delete after commit and let the hourly purge retry.
- **A vertical drag on a swipeable row must scroll.** The swipe opens the drawer only on a mostly horizontal leftward drag; a rightward drag does nothing (it would fight the iOS back swipe and Android edge-back).

## Splits redesign and settle with a payment (2026-12-12, #182-#188)

- **Engine writes inside `tester.runAsync` hang widget tests.** Start the write, pump frames, then await it (see the `_write` helpers in `split_payment_step_test.dart` and `settlement_flow_test.dart`).
- **`dart format` or `flutter gen-l10n` over the whole tree rewrites `mobile/lib/platform/contract.g.dart`,** and `npm test`'s `gen_contract --check` then fails. Restore the file from `main` (`git checkout main -- mobile/lib/platform/contract.g.dart`).
- **A payment has a split share or a settlement link, never both, and clubbed payments get neither.** Do not offer an already split or linked payment in "Pick a payment", and clear the other decision before writing one. The same holds the other way round: a split or settled payment is never clubbed, or the group's net counts its full amount. Refusing only the split of a clubbed payment was not enough (2026-12-23).

- **A system pointer cancel ends a drag with `onEnd`, not `onCancel` (2026-12-13).** Flutter's drag recognizers finish an accepted drag through `onEnd` when the OS cancels the touch (a notification, a call, the system gesture), so code that commits "past the threshold" in `onEnd` also commits on a cancel. Track the cancel with a `Listener.onPointerCancel` flag (reset on pointer down) and spring back instead. Fixed in `swipe_action.dart`, `swipe_deck.dart`, `fincy_bottom_sheet.dart`, `fincy_refresh.dart`; any new drag must do the same and test a cancelled drag.
- **Spring simulations stop within tolerance, a hair off target.** Snap to the exact target when the animation completes, and never let content paint outside its box while it is (nearly) closed: the swipe panel's label used an `OverflowBox` and stayed visible after a short swipe.

## Missed money final review (2026-12-13, `feat/missed-money`)

- **Android's picker copy is in `getCacheDir()`, not `Directory.systemTemp`.** `file_selector_android` copies a picked file to `<cache>/<uuid>/name.pdf`; `Directory.systemTemp` is `getCodeCacheDir()`, so `path.startsWith(systemTemp)` is never true and the copy stays. Compare against `getTemporaryDirectory()` (path_provider) with a trailing separator (so `<cache>-other` is not inside), delete only paths strictly inside it, and remove the emptied `<uuid>` folder too (`discardPickedCopy`).
- **A bare "Bal" is not an account balance.** `balanceIn` accepts an optional "avl" prefix, so "Outstanding balance Rs 2,000" and "non-maintenance of minimum balance Rs 3,000" read as balances and made false gaps. Only `storedBalanceIn` decides what is kept: an avl/avail/available/total avail/clear prefix, no outstanding/due/min/minimum/limit word before it, never on a card payment (a debit card ending and its account would be two accounts).
- **A false balance gap tells the user money left unseen.** A debit card SMS names the card's ending, not the account's; SBI has two row names; one drop can be several payments that name no account. The detector must consider all of these (compare banks with `Parser.sameBank`), spend each payment on one gap only, and never let a credit card payment explain an account drop.
- **A statement import must match under every name the ledger holds the payment by.** Typed-in rows (bank "Manual", or the bank of a gap's "Add it"), payment-app and unknown-bank rows, a 3-digit masked ending against its 4-digit form, and one bank's two row names ("SBI" from UPI alerts, "State Bank of India" from ATM alerts). Compare banks with `Parser.sameBank`, accounts with `sameAccount`, and "typed in" as "no source events", never `bank == manualBank`.
- **One-pass matching doubles payments (2026-12-23).** Each statement row took its best ledger row and kept it, so a later row that fitted only that one was added again while another ledger row stayed free. Let rows move (`makeRoomFor` in `statement_import.dart`). A test that only counts matches no longer proves which row was preferred: check the row taken (`matchedOnDay` in the test).
- **A debit card SMS carries the card's ending, a statement the account's (2026-12-22).** Matching on the ending alone added every debit card payment a second time. Debit and credit cards share `PaymentMethod.card`, so only a stamp in `debitCardTemplateIds` lets another ending match; a new debit card template goes in that set.
- **The card ending rule must hold in both orders (2026-12-23).** The importer matched a debit card SMS to the account's statement row, but an SMS arriving after the import still added the payment again. `matchAcrossChannels` takes the same rule, and writes the card ending on the row: without it the payment's email, seeing a row that is no longer statement-only, adds it a second time.
- **A statement row has a day, not a time.** The import puts it at noon IST (or beside a matched neighbour), so the 15-minute and 6-hour windows of `matchAcrossChannels` never reach it. Statement-only candidates match on the IST day (±1) and take the message's real time.
- **Words that are notices in a notification are payments in an SMS.** "has been initiated", "is being processed" stop a notification (the app says it is not done) but describe a made payment in a bank SMS ("NEFT ... has been initiated"). The notice list is per channel.

## Message reading (2026-12-22, `fix/message-reading`)

- **The parser is not the first reader: the gate is.** SBI's "debited by 250.0" and Union Bank's "Rs:500.00" had templates and passing corpus tests, but the phone's gate dropped them. The corpus test now also runs every payment through `GatePolicy`. A new amount wording needs both.
- **A reference must hold a digit.** `ref` + `[A-Za-z0-9]{6,}` reads "Reference number 6345..." as "erence" and "number", and every payment of one amount then joins one row. A shared reference also joins only within 6 days (`referenceWindow`), because a customer number repeats every month.
- **A bank quotes the limit in many ways.** An amount within a few words after "limit" or "lmt" is a limit, never the spend, unless a money verb stands between ("Overdraft Limit A/c XX1234 is debited by Rs 500"). A foreign-currency alert often quotes no other rupee amount, so it makes no payment.
- **`reclassify()` never runs inside a transaction.** With one classify running and a second queued, the transaction waits for the second and the second waits for the database: every later query hangs. Reclassify after the commit.
- **A parser fix corrects only what is read again (2026-12-23).** SMS are read again after a bundle update; emails were not, so a misread email stayed wrong. A fix to the generic reader needs a bundle version bump: `staleEmailIds` and `needsRescan` both key on it.
- **A typed-in name is not a payee to learn from (2026-12-23).** A hand-added entry's `counterparty` is a title the user gave one entry (#27, #78). The classifier tells such a row by its lack of source events, so a test row that stands for a bank payment needs a `source_events` row and a `txn_events` link.

## Read after the row lock (2026-12-23)

- **A row loaded before `select ... for update` stays stale.** MikroORM's identity map hands the transaction the entity read earlier, so a field set to the value it *used* to have is not written. Two edits of one split then saved shares that did not add up to its amount. Lock first, then read with `refresh: true`, then validate and write (`updateSplit`).

## A row Fincy adds is a row to everything that reads rows (2026-12-23)

The cash part of a split share (#96) is a transaction with no events, the same shape as a hand-added entry. Anything that treats "no events" as "the user typed it" would then act on it: statement import matched a bank row to it (and dropped the real payment), recurring counted it as a second charge, Today and category questions asked about it, and the fast classify tier could pair it as a transfer. Check `cashParts` wherever rows are matched or counted as separate payments. A new one-off backfill that forces `reclassify` also reruns scan matching and expiry, so only force it when there is something to backfill.

## A linked copy must stay out of every read of `transactions` (2026-12-23, #225)

A payment linked as the copy of another keeps its row but gives its messages to the kept payment, so it has no events and no classification row. New code that reads `transactions` directly would count it, take it for a hand-added entry, or wait forever for its classification. Read through `classifiedTransactions`, or add the `notACopy` filter. A list of hand-added entries (`typedEntries`) must skip copies too: they look typed in, and a rescan then held a real payment out of the totals. Two more traps: a later message is compared with the time of the nearest linked reading, not only the kept one's; and Gmail's "delete email payments" must never take an entry the user typed that holds a copy's email. A typed entry that is kept has no messages of its own: one that joins it belongs to its copies. Ask `_Links.joined` where it goes, and never leave it on a typed entry with no copy, or hand it to a hand-added copy: the email delete would then take that entry. The kept row's own bank, account and payee are only one reading of a linked payment: code that asks whether a message or line is this payment must ask `sameReadings`, and code that writes what a joining message says must go through `fillLinked`, or undo leaves it on the typed entry.

## Sharing one ledger read between callers (audit #81)

- **Do not key a cache on drift's table notifications.** They arrive as stream events, so a caller can run before the cache hears of a write. `_readLedger` asks SQLite (`total_changes`, `data_version`) at each call.
- **`total_changes` does not go back on rollback.** A result built inside a transaction and kept would show rolled-back rows. Reads in a transaction are never kept, and never join a build from outside (its queries wait for the transaction: deadlock). `FincyDatabase.transaction` marks its zone for this; `exclusively` does not, so do not read the ledger inside it.
- **Both numbers are per connection.** A read pool (`readPool` on `NativeDatabase`) would break the sharing: two reads could ask different connections.
- **The shared lists are unmodifiable.** Sort a copy, as `watchLedger` does.

## "Cannot tell" is not the same answer for dedup and for transfers (2026-12-23, #208)

`PayeeBook.conflict` asks whether two messages can be one payment, so a shop against a person is "cannot tell" and they merge. Self-transfer pairing needs the opposite bias: use `differentParties`. Its limits: one shared word is one party ("Ravi Kumar" and "Rajesh Kumar" still pair), so that a self-transfer spelt two ways is not broken; and an own UPI id with an unrelated handle pairs only when the other leg names the user. A classify rule change does not reach stored rows until something runs a full classify: an app with no user name and no new message never does, so add a one-off cursor in `_ensureClassified`.

## A payee rule also decides what counts

- **Symptom:** ATM withdrawals that counted before were held in review after an update; a rescan took them out of spend.
- **Cause:** a generic row counts only with a payee or a reference (#166). Refusing the machine's place as a payee left withdrawals with neither.
- **Fix:** cash from a machine is marked by its template stamp and counts with no payee. When you tighten a payee rule, rescan a ledger built by `origin/main` and check every counted row.
- **Also:** a payee deny list matches instruction phrases ("call us", "manage your"), never a first word: "Call A Cab" and "You Broadband" are shops.

## Same facts, different stamp

- **Symptom:** an old held ATM withdrawal stayed in review after an update, while a fresh import counted it.
- **Cause:** the rescan refreshed a guess only when bank, direction, account or payee changed. Counting also depends on the template stamp (`generic.cash`).
- **Fix:** `_refreshGuess` compares what of the stamp decides counting. A new rule keyed on the stamp goes into `_countingOf`.


## Whose account: read every account once

- **Symptom:** each fix to one transfer wording broke a neighbouring one. A loan's number was stored as the user's account, "your Avl Bal" held a debit, and one ATM withdrawal told under a card and under an account counted twice.
- **Cause:** direction, account ending and own-transfer each had their own regexes for "whose account is this".
- **Fix:** `accountMentions` (`parse/account_mentions.dart`) finds every account once and records only what the text states: the side of the payment, "your", a person's name, a loan or bill. Add a new wording there, never a regex in one caller. Where the text does not say, it says nothing, and the callers keep the plain reading (the first masked account).
- **Names:** read the whole phrase before the account, never one word: "MOHAN S a/c", "ANAND MAHINDRA a/c". Only the sending bank's own words (`BankInfo.words`) are not a person, and "gold" or "royal" is an account type only after "your" or a bank word. "Your Airtel account" is not the user's bank account.
- **Direction first, then the account:** in a credit the "to" account is the user's, in a debit the "from" account.
- **Cash:** a withdrawal under a card's ending may be one payment only with something that could be cash (`cardAndAccount`, `narrationCouldBeCash`): never with a UPI id, a 12-digit reference, a shop or a credit card. "ATM" or "WDL" in a statement row is cash whatever its reference. A row starting POS, ACH, CHQ, EMI or NEFT is not cash, even with those words. A rescan must judge rivals as ingest does: two SMS of one kind are two payments.

## A rescan that finds payments can double what the user typed

- **Symptom:** an alert was dropped or held, so the user added the payment by hand. A newer bundle reads it on the rescan, and the month counts it twice.
- **Fix:** on a rescan only, a newly counted payment with a typed entry (no message made it, and it is not a split's cash part) of the same amount and direction within a day is held. A `typed_hold:<id>` cursor on the entry records the row it stands for, so one entry holds one payment and a second rescan decides the same. It is not in `user_decisions`: the user decided nothing. A row the user confirmed stays counted, and a payment that counted before the rescan counts again when the rescan makes it again. Read the typed entries once per rescan (`typedEntries`): a day of one amount holds hundreds of rows.

## A template that reads only how a message opens

- **Symptom:** a new template that stopped at the date lost the payee and reference written after it, and counted "... could not be completed".
- **Fix:** mark it `guarded` in the bundle. Never copy failure words into the pattern, and never let a reading replace a stored payee, reference or cash mark with nothing.

## One query per candidate row

- **Symptom:** importing 10,000 messages took nearly twice as long, and the engine check on GitHub passed its two minute limit.
- **Cause:** matching a message looked up the events of every payment of its amount near it, one query for each: about 145 queries a message on a busy day.
- **Fix:** `eventKindsOf` (`store/database.dart`) reads the events of all candidates in one query. `test/ingest_query_count_test.dart` fails when a message's queries grow with the ledger. Compute per message, never per row.

## A failure word in a closing line

- **Symptom:** "Next EMI is due on 03/01/27", "Cancel in app" or "Do not click on suspicious links" after a completed payment made no row, and a rescan took a counted one out.
- **Fix:** only a clear failure counts anywhere (`_undone`). A weak word (`_doubt`) counts up to the sentence with the amount, never after "if", and then the generic reading is used. "is due" and "timed out" there also hold the row. Never drop a message on a weak word.

## A fixed title over a figure that switches

- **Symptom:** Insights on Received showed "Spending overview" over the money received, "3 categories" over payers, and a tap opened a calendar that shows spending only. The same bug was on many screens.
- **Cause:** the number follows the tab, but the words and the tap around it were fixed; one test even pinned the fixed title.
- **Fix:** choose the words and the route in the same `switch` as the number (`UI_RULES.md`, "Words that follow the data"). Test each side of a switch for its words, not only its number.

## A derived provider resuming under a returning screen

- **Symptom:** "setState() or markNeedsBuild() called during build" when a page closes and the screen under it comes back.
- **Cause:** a covered screen pauses its Riverpod subscriptions. If the deck of dealt colours changed meanwhile, a provider derived from it (`dealtProvider`) rebuilds as the subscription resumes, in the middle of a build.
- **Fix:** widgets read colours with `ref.groupDealt(key)` (`app/dealt.dart`), which watch `dealDeckProvider` itself. The same holds for any provider that only combines others: compute it in the widget. `test/app/dealt_resume_test.dart`.
- **A banking word can be a person's name (2026-12-24).** `Will`, `Bob`, `Bal`, `Date`, `Kotak` and month names passed the mask's allow list. A new allowed word that is also a name goes in `_alsoNames` (`mask_sample.dart`) with the banking context that keeps it. Server and phone checks share `backend/test/fixtures/bank_samples.json`.
- **Removing a warning can remove the evidence (2026-12-24).** Stripping "Do not share OTP" left the code behind it looking harmless. Keep the warning when digits follow it, and do not read "will be debited" as money moved.
- **Cap the total, not each step or part (2026-12-24).** A running calculator term clamped before a later `÷` gave a wrong amount with no error; settle-up parts capped one by one added up to more than the payment. Clamp the final total; fill parts cumulatively.
- **A moving snack or card keeps `pumpAndSettle` running (2026-12-24).** Brass silk flows on notices too, so a test that settles after a snack waits until the snack has gone and then finds no text. Override `ambientMotionProvider` with false in the test's own `ProviderScope`.
- **An empty amount opens the pad by itself (2026-12-24).** The sheet covers the form, so a test that taps the form first finds nothing. Use `tapPastPad`, `typeAmount` or `closePad` from `test/support/amount_field.dart`.
- **`AppLifecycleListener` asserts on a jump in state (2026-12-24).** It throws when the app goes to `resumed` without the states between. Use a `WidgetsBindingObserver` where any order can come.

## A `PopScope` in a modal sheet blocks more than Back

A tap on the barrier and the sheet's swipe down both close through `maybePop`, so a `PopScope(canPop: false)` in a sheet stops them too (a swiped sheet then slides away and never pops). The split drawer takes system Back with a `BackButtonListener` (check `ModalRoute.isCurrent`: it also hears Back meant for a sheet above) and dismisses a swipe with `pop` (`FincySheetDismiss`). The payment popup has no `Router`; its form hands its step back to `PopupFrame` (`PopupBack`).

## A failed silent token is not "consent gone" (2026-12-25)

`silentToken()` answers null only when the user must act: the plugin's own null (no consent), `canceled` or `userMismatch`. Every other `GoogleSignInException` is thrown, so a poll retries and "Sync now" shows Offline. Catching all of them showed "Reconnect Gmail" after a network failure and switched the background read off.

## `return future` inside `try` is not caught there (2026-12-25)

An `async` method that does `return _firebaseResult(...)` inside `try` lets that future's error skip the `catch`, so a `getIdToken` failure was never mapped to `SignInFailure` and the sign-in screen stayed busy. Write `return await` inside a `try`.

## A default that follows a permission must not be cached (2026-12-25)

The "Payment alerts" default is the notification permission. Read once, it kept the answer from before the user tapped Allow. `enabled()` reads again until the user has set the switch here.

## Rules two screens must share (audit, 2026-12-25)

- **A usual month:** use `usualMonth` (`compare_periods.dart`): finished months covered in full from `firstPaymentAt`, ₹0 months included. A partly seen first month pulls it down. A test with a faked `trendsProvider` needs a ledger that starts before those months.
- **A cash part** (`cashPartOf`) adds to a total, never to a count.
- **A date preset** must clear picked `from`/`to`, as `withDates` clears the preset.
- **A capture-then-write action with Undo** needs a busy flag: a second tap captures the half-written state and its Undo replaces the good one.


## Pickers that open in place (2026-12-25, #254)

- **Opening one box closes another, and the page moves under the finger.** When the box that closes is above the tapped category, everything shifts up and the category can leave the screen. `SubcategoryBox` follows until both have finished moving, keeping the line above it in view too. An animation's first tick is at time zero, so "nothing moved this frame" does not mean it has ended.

## Text in an amount field is the amount (2026-12-25)

The split form reads its total back from the field. Built with `formatRupees`, which rounds to whole rupees (#255), a ₹99.50 payment was split as ₹100. Fill an amount field only with `paiseToField` or `paiseToInput`.

## A sum of past spending reads like a payment (2026-12-25)

"Rs.12,000 spent on your card XX1234 in Nov. Reach Rs.20,000 and unlock 5% cashback" has the shape of a payment with an offer under it. The offer is a footer only when the text before it names the day, reference or balance of one payment (`_debitDone` in `parser.dart`).
