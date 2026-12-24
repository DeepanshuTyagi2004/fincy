# Fincy — Code Review Checklist

Use this list for every change. Not every item applies to every change. Skip the ones that clearly do not apply, and do not skip the privacy section.

## Correctness
- [ ] The change does what it claims to do, and edge cases are handled (empty, null, malformed input).
- [ ] Money is handled as integer paise. No `double` arithmetic on amounts.
- [ ] Timestamps are stored in UTC, and timezone conversion happens only at display time.
- [ ] Debit and credit direction is never guessed. Unknown stays unknown.
- [ ] Missing transaction fields are left empty, not invented.
- [ ] No financial event is silently discarded. Rejected or unknown events are recorded with a reason.

## Privacy and security
- [ ] Raw SMS or notification text is not logged, sent to analytics or crash reports, or uploaded.
- [ ] OTPs, PINs, passwords and auth secrets are never parsed into storage or transmitted.
- [ ] Account and card numbers are masked wherever they are stored or displayed.
- [ ] No secrets or API keys are in code or config committed to git.
- [ ] Any new data collected or sent is necessary and covered by an existing consent, or the consent docs are updated.
- [ ] Data deletion and export still cover any new tables or fields.
- [ ] Real personal SMS are not used as fixtures. Fixtures are synthetic only.
- [ ] A new table has a `DataLifecycle` policy (the registry test fails otherwise).
- [ ] No Kotlin type that holds message text is a `data class`. Pigeon DTOs carrying text are built only in `ContractHost.kt`.
- [ ] Nothing after `Parser.parse` accepts `RawText`. No new free-text field without a closed-construction type (like `CounterpartyName`).

## Gmail link (`SECURITY.md`, `GMAIL_SETUP.md`)
- [ ] Email text, subjects, headers and the sender list are never logged, stored or sent; only the address and the last-sync time are persisted.
- [ ] The only scope is `gmail.readonly`; no server auth code, refresh token or backend call carries Gmail data.
- [ ] Linking happens only after the in-app disclosure (onboarding `email` step or Settings page); "Not now" leaves a working app.
- [ ] `GoogleSignIn.instance.initialize` runs once (`ensureGoogleSignIn`); no second call.
- [ ] Unlink revokes, clears state and stops a running sync; "also remove" deletes only rows whose every event is email.
- [ ] Revoked consent shows "Reconnect Gmail" and loses nothing; 429 backs off and stops the run.

## Payments, premium and security (`SECURITY.md`)
- [ ] Purchases, entitlements and refunds are decided on the backend only; no feature unlocks from a client-side flag or client-supplied price, product or state.
- [ ] Google purchases are verified server to server and acknowledged within 3 days; Apple transactions and notifications are verified to Apple's root; webhooks are authenticated, idempotent and re-read state from the store.
- [ ] On-phone premium extras need a valid, unexpired, device-bound entitlement token; free features, export and delete never depend on integrity checks.
- [ ] Every API query is scoped to the authenticated user in the data layer, with a cross-user access test; request schemas are strict.
- [ ] New endpoints have rate limits; errors and logs carry no tokens, OTPs, purchase tokens or message text.
- [ ] Tokens and keys live only in Keystore/Keychain or the secret manager; release builds keep obfuscation, R8 and `debuggable=false`.

## Milestone 2 areas (sessions, purchases, splits, registry, deletion, lock)
- [ ] **Auth and session:** an auth change keeps refresh rotation and reuse revocation, logout-all, the `409 identity_conflict` (no auto-merge), `503 provider_unavailable`, hashed phone rate-limit keys and the emulator host rejected in production. Tokens live only in the Keystore or Keychain. A forced 401 sign-out does not wipe local data; only explicit sign-out and delete do.
- [ ] **Purchases and webhooks:** the server decides from the store's answer only; the account link must equal the user id; sandbox is rejected in production; revocation stays sticky unless the store event time is newer; webhooks are idempotent and in any order; the app completes a purchase only after the server accepted it.
- [ ] **Split limit races:** the daily limit, ticket and countdown are enforced on the server inside one transaction with a lock taken through `em.execute`; group join caps (50 members, 20 uses) are race-tested. The client never decides the limit.
- [ ] **Registry privacy:** the stored key is the pepper HMAC, never the client hash; reads and writes need opt-in; a result needs 5 or more distinct opted-in voters; nothing below that threshold leaks a count.
- [ ] **Account deletion:** a new table or column that holds user data is added to `cleanupDeletedAccount` and to the deletion table in `SECURITY.md` §6 (deleted, anonymised or kept, with the reason); background jobs skip deleted users.
- [ ] **Offline premium:** grace is judged against the backend-raised high-water time, the token `sub` must match the signed-in user, and sign-out clears the cache.
- [ ] **App lock:** the lock covers cold start, sign-in, 60 s in the background and a set-back clock; a phone that cannot check stays locked.

## Ingestion and parsing
- [ ] New or changed templates have regression fixtures, both positive and negative.
- [ ] Parser rules are config or data driven, not one-off regexes scattered across files.
- [ ] Parser version is bumped when extraction behaviour changes.
- [ ] Deduplication does not merge distinct transactions that only share an amount and close timestamps.
- [ ] Refunds, reversals, failed and pending states are handled, not treated as normal debits.
- [ ] A template change bumps its `rev` (the bundle guard quarantines it otherwise) and adds synthetic fixtures.
- [ ] A credential-shape change has Dart and Kotlin gate-parity fixtures.
- [ ] Unknown direction never merges by proximity, only by a strong reference.
- [ ] Non-financial messages leave no row (counter only).
- [ ] **New bank template:** a positive fixture, a promo or declined negative from the same sender, and the safety checks (amount not the balance, direction verb agrees); unconfirmed formats are `verified: false`; a no-reference, no-payee template is `companion: true`; the bundle version is bumped (it triggers the rescan).
- [ ] **Merchant entry:** an alias that is a common name or word is `ambiguous: true`; the alias matches its own sample and no person's UPI ID; category is one of the 14 keys; no duplicate alias.
- [ ] **Pattern or transfer detector:** pure and deterministic; covered by two synthetic users (one it must fire for, one it must not); a pattern's decision stays in `pattern_candidates`; account digits compared by suffix; the user's decision beats the rule.
- [ ] **Notification allowlist:** `NotificationAllowlist.kt` equals `notificationApps` in `bundle.json` (test-checked); no SMS or messaging app is on it; a new package is a payment or bank app and its name was verified; the queue still holds only package, title, text, time and key, is capped, and is deleted only on ack (peek never deletes); nothing logs notification text.
- [ ] Engine behaviour changes were checked against the full app suite as well as the engine suite.

## Statement import (`SECURITY.md`)
- [ ] Statement text, PDF and password are never stored, logged or sent; rows stay on the phone.
- [ ] Statement rows are inserted directly and never go through the cross-channel match; statement events are not balance snapshots.
- [ ] Any new exhaustive `switch` on `Channel` handles `statement`.

## Scan to pay (`GOOGLE_PLAY_COMPLIANCE.md` §3.2, `SECURITY.md` §8): only when re-enabled
Scan to pay is switched off (#92, #94). Check the items below only if you turn it on again. While it is off, check that no scan entry point is reachable and that the merged release manifest has no `CAMERA`, camera `uses-feature`, `ScanWidgetProvider`, `ScanTileService` or `android.app.shortcuts`.
- [ ] **Lock path:** the scan route is the only route open while locked, shows no financial data, and every way out while locked lands on `/lock` (never Home).
- [ ] **QR parsing:** tampered QRs are rejected (repeated keys, odd key names, a fragment, control characters, userinfo, bad or missing CRC or TLV length); a scanned UPI URI is forwarded as scanned and a Bharat QR is converted to a `upi://pay` URI from its parsed fields; the payee name is never taken from anything but the parsed QR.
- [ ] **Hand-off:** only `upi://` leaves the app, guarded on the native side (Android and iOS), not only in Dart.
- [ ] **Permissions:** `CAMERA` asked the first time the scanner opens, never at onboarding; `uses-feature camera required=false`; no storage or media permission added; gallery goes through the Android system photo picker (`useAndroidPhotoPicker` set), and the picked copy is deleted right after it is read.
- [ ] **Entry points:** no launcher `activity-alias` and no second launcher icon (#90); the widget receiver is `exported=false` and its `PendingIntent` is immutable and explicit; the shortcut keeps id `scan_to_pay` and targets `MainActivity` with `fincy://scan`.
- [ ] **Default UPI app (#91):** the saved app opens directly with the scanned URI unchanged; a saved app that is uninstalled or refuses asks again (never silently falls to the chooser); an empty app list (iOS) falls back to the system hand-off; only the `upi` scheme is handed over; Settings › Scan to pay › Default UPI app shows the app or "Ask on first scan".
- [ ] **Privacy:** no image is stored (the picked gallery copy is deleted right after reading), logged or sent (the ML Kit SDK sends diagnostics only, declared in the Data safety form and the privacy page); `scan_intents` stays on the phone and is covered by the retention rule and `wipe()`.

## Android and platform
- [ ] Platform channel contracts are typed and versioned, and both the Kotlin and Dart sides are updated. The contract changes only in `pigeons/platform_contract.dart`, and the generated output is regenerated (`dart run tool/gen_contract.dart --check` passes). `lib/platform/contract.g.dart` is never hand-edited or `dart format`ted.
- [ ] The BroadcastReceiver does minimal work and hands off to WorkManager (`SmsReceiver` only gates and kicks a read).
- [ ] The app behaves correctly when permissions are denied, revoked or never granted.
- [ ] No Accessibility Service misuse, hidden APIs, or permission workarounds.
- [ ] No new manifest permissions without a stated justification (and a Play policy check for restricted ones).
- [ ] From the SMS group, only `READ_SMS` and `RECEIVE_SMS` are declared. No `QUERY_ALL_PACKAGES`; other apps are found through `<queries>`.
- [ ] The notification listener allowlist contains no SMS apps.
- [ ] A change in how SMS-derived data is used, shared or sent (new backend field, new SDK, registry change) is checked against `GOOGLE_PLAY_COMPLIANCE.md` §2.4, and the Permissions Declaration Form, Data safety form and privacy policy are updated if needed.
- [ ] No SMS-derived data (amounts, merchants, UPI IDs, categories) reaches analytics, crash reporting or ads SDKs.

## Architecture and code quality
- [ ] The code follows `CODING_RULES.md`: clean, simple, readable, no unrequested abstraction or dependency (ponytail).
- [ ] The feature works on both Android and iOS. Platform-specific code is limited to what the platform forces.
- [ ] Backend data access goes through MikroORM. MongoDB is used only with a logged decision.
- [ ] Business logic stays out of widgets, and parsing and classification are pure Dart.
- [ ] Business logic lives in `packages/fincy_engine`, never in `lib/`. A new public engine symbol is an explicit `show` diff in the barrel.
- [ ] Each table keeps one writer (ARCHITECTURE §9). The UI mutates only through `engine.apply`.
- [ ] No unnecessary abstraction, and no premature microservices or layers.
- [ ] Merchant and category logic lives in one place, not duplicated across files.
- [ ] DB schema changes include a Drift or backend migration, a schema dump and migration test (`drift_dev make-migrations`); `database.steps.dart` is not kept.
- [ ] Names, types and API contracts are explicit, with no `dynamic` where a type is known.

## UI
- [ ] No raw colours, font sizes or spacing numbers in `lib/features/` or `lib/widgets/`: everything comes from theme tokens (`UI_RULES.md` §2).
- [ ] Screens use `FincyScaffold` and shared components; no one-off restyling.
- [ ] Safe areas, keyboard, 200% text scale, 320 dp width, dark theme, long text and large amounts are handled, and widget tests cover them (`UI_RULES.md` §5-§6).
- [ ] Loading, empty, error, content and permission-missing states exist.
- [ ] Money uses the shared formatter (Indian grouping) and is never shown by colour alone. User-facing text comes from localisation files.
- [ ] Mono (`UI_RULES.md` §2-§3): no teal, orbs, rings, dot matrix, glows or decorative dots; colour only means a category or a group's dealt colour (logos keep theirs), and asking cards are black and brass; no private copy of a shared part.
- [ ] A list that can pass 8 entries has search (`ListSearch`), and totals above it still count the whole list. A typed amount uses `AmountField` or `AmountPad`, never the phone's keyboard.
- [ ] Anything that shows one payment opens its details on tap (#236); where it can also be chosen, a separate tick or button does that.
- [ ] Both themes (ink and paper), 320 dp, text scale 2.0, reduced motion, 48 dp targets; the screen was rendered with `test/support/shoot.dart` and compared with its pick in `docs/design/mono/picks/`.
- [ ] Nothing changes size or content in one frame (#251): `Morph`, `Reveal` or the sheet's own motion. On a pad, the amount being typed stays in view.
- [ ] A widget test with a `ProviderScope` sets `ambientMotionProvider` to false.

## Consistency across screens (owner rule, 2026-12-09)
Check this in every final review, not only for the screens a change touches.
- [ ] One concept, one source. Wherever the same thing appears on two screens (a preview and its "View all", a tile and the page it opens, Home and Insights), both read the same provider or list. A preview shows the first N of that list; it never filters or adds items on its own. Counts on one screen match the list on the screen it opens.
- [ ] One concept, one look. The same kind of item (a habit, a pattern, a linked group, a transaction, a merchant) uses the same card or row widget everywhere it appears.
- [ ] Totals agree. Spend, income and counts for the same period match across Home, the calendar, Insights, the category and merchant views, and exports. Linked, clubbed, transfer and excluded rows are treated the same way everywhere.
- [ ] A tap opens what it shows. A row or tile that names a filter ("Blinkit · 2 payments", a category, a day) opens a list with exactly that filter and count.
- [ ] One colour, one meaning. Words, badges and colours keep the same meaning on every screen. A count badge is never a bare number on one screen and a dot on another.

- [ ] Words follow the data. For each switch (direction, tab, period, filter, platform, one or many), every title, caption, hint, empty state and spoken label still says what the figure is, and the tap opens that figure's list.

## Category questions (Just paid cards, #135-#140, #200)
- [ ] A question is keyed with `payeeKeyOf` from the stored row's payee, never `spendGroupKey`; no payee means `txn:<id>` and "Just this payment" only.
- [ ] A guess never sets a category or changes a total; only the user's answer does. Credits, transfers, card bills, `needsReview`, excluded rows, clubbed members and anything with a category source are never asked about.
- [ ] Every answer shows the Fincy snackbar with Undo, and Undo restores the earlier state (`removeRule` or `clearCategory`).
- [ ] The scope (Always or Just this payment) lives outside `QuestionCard`; a swipe, Yes and the sheet all use the same scope.
- [ ] Home and Full view read the same list; Full view works on a snapshot.
- [ ] No `SnackBar(` outside `fincy_snack.dart`.

## Deleting a hand-added entry (#202)
- [ ] Only a row with no source events can be deleted (`DeleteEntryResult.notManual` otherwise); a split or settlement link blocks it (`hasSplit`) and the app offers to open the split. The confirmation is a dialog, and the split-first dialog scrolls at large text.
- [ ] The classification, decisions, payment prompt and group membership go with the row, and its payment alert is cancelled. A `suggested` group is deleted; a `clubbed` or `separate` one keeps its other members and never hits a member-key clash.

## Payment alerts and popups (#143-#147)
- [ ] Alerts run only while the alerts switch is on: the SMS receiver is enabled and disabled by `AlertsSwitch`; off means no background work and a cancelled queued read (#144).
- [ ] The SMS receiver gates in memory and stores, logs or passes on no text; no message text in WorkManager input or a `data class` outside `ContractHost.kt`.
- [ ] Only one engine ingests at a time (the ingest lease, owner-keyed); a lease is released on every exit path, including a thrown attach and a destroyed engine; a gone engine's owner is retired, not only released.
- [ ] A write from another engine is followed by `ledgerChangedElsewhere` and `notifyExternalWrite()`.
- [ ] A notified payment is never posted again; a payment that is handled, or no longer dated today IST, is cancelled.
- [ ] The lock-screen version says only "New payment" (child and summary), and hidden amounts stay masked in the full text.
- [ ] A today payment is not in Just paid, Home and `/today` read the same list, and a body tap opens the payment it names (`/txn/<id>` only).
- [ ] The popup asks for the app lock first and never shows payment data while locked.
- [ ] The popup and background engines open the ledger with `allowFreshStart: false`: they never create keys, set a file aside or recreate the DB.
- [ ] `openAppAt` and launch routes accept only `/txn/<digits>`, `/paywall` and `/balance-checks` (and `/scan`, `fincy://popup/...` in Dart); one popup per notification tap.
- [ ] Home "Today's transactions", `/today` and the notifications show the same payments and count; a card tap opens `/today` at that payment; the list rolls over at IST midnight.
- [ ] The Settings alerts switch shows on only with the stored flag and the OS notification permission, and the SMS disclosure sentence (`disclosureAlerts`) shows before `RECEIVE_SMS` is requested.
- [ ] Split from a payment marks it handled; a failure of that mark never fails the saved split.
- [ ] Split sheet (#168): every split type (equal, exact, percent, shares, adjust) saves through `buildSplitDraft` with every `SplitBlock` mapped to a message; payer not you works; your share 0 saves only in a group (else "Pick a group..."); device-only entries are written only after the server save succeeds; a server `invalid_members` or `not_connected` refreshes the people and writes nothing; the popup keeps Save in view at 320 dp, 150% text and the keyboard up.

## Settle-up, custom budgets and split allowance
- [ ] Several payments on one settle-up: parts are written in one transaction, never more than what is left of a payment; one payment across several settle-ups; deleting a settle-up (here or by the other person's push) releases only its own parts.
- [ ] Custom budgets: a payment counts once; week, month and fixed dates; transfers and excluded rows do not count; the table has a `DataLifecycle` policy and an upgrade test.
- [ ] Split allowance is advice only: the server enforces the limit on save; offline, slow or an older server opens the form; editing never asks.
- [ ] A masked bank sample is sent only with `FINCY_BANK_SAMPLE`, after the user saw it and ticked; nothing unmasked leaves the phone.

## Tests
- [ ] Tests are feature-level unit or integration tests, not bloated, and need no emulator or device (`CODING_RULES.md` §4). Coverage stays at 100%.
- [ ] Unit tests cover parsing, classification and reconciliation changes.
- [ ] Tests pass locally (`flutter test`, `dart test` in the engine, backend `npm test` and `npm run typecheck`), and `analyze --fatal-infos` is clean in both packages, including the architecture tests.
- [ ] See `TESTING_CHECKLIST.md` for what to test.

## Docs
- [ ] The relevant `docs/` files are updated (architecture decisions, new footshots, checklist changes).

## Payment notification swipe (#169, #170)
- [ ] A swipe means yes on Android 14+ only; a group swipe confirms nothing (`SwipeJudge`, decided swipes stay as neighbours); Android 13 keeps the Yes button; `PendingSwipes` stores no message text.

## Splits full (#175-#181)
- [ ] Every split entry (swipe, transaction page, + chooser, Just paid, Today, group page, popup) opens the same drawer; the amount agrees on the row, the page, Home and Insights.
- [ ] A change to a payment's page was looked at in both themes for a spend, a payment with no category, money received, a transfer, a split payment and one left out of totals; words on the silk use the asking card's ink, which `OnAskCard` swaps with the page's.
- [ ] A payment the user split counts only their share in the month, budgets and Insights; edit relinks the share and delete clears it; a payment paid by someone else links nothing.
- [ ] Swipe: a leftward drag past 30% or a fling opens the drawer; a vertical drag scrolls; a rightward drag does nothing; credits, linked and excluded rows are not swipeable; screen readers get a "Split" action.
- [ ] Removing a member, leaving or deleting a group with an unsettled balance is refused with a clear message.
- [ ] A settled person's page still opens with the history and offers no settle action; "Not found" is only for a person the user shares nothing with.
- [ ] A split with someone not on Fincy is blocked ("needs to join Fincy first"); the invite message is sent by the user; no select-all, no list upload, no `READ_CONTACTS`.
- [ ] Phone numbers never appear in logs, errors or push bodies; the add-person note is shown.
- [ ] A file is read only by the people in its group or split (404 otherwise, including a member who left); S3 stays private with SSE; `BLOB_BUCKET` is set in production.
- [ ] Photos: type, size and 4-per-split limits hold; a failed upload does not lose the split.
- [ ] Push: the token is registered on sign-in and removed on sign-out and account deletion; the "Split updates" switch is respected; a tap opens the invite, group or split.
- [ ] Tab order: any order keeps the selected tab, the + slot and the first-tab start; invalid stored data falls back to the default.
