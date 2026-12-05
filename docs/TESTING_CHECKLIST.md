# Fincy — Testing Checklist

## Before every PR
- [ ] `flutter analyze --fatal-infos` (app) and `dart analyze --fatal-infos` (`packages/fincy_engine`) report no issues.
- [ ] `flutter test` and `dart test` (engine) pass, including both architecture tests and the lifecycle registry test.
- [ ] Backend `npm run typecheck` and `npm test` pass (in `backend/`).
- [ ] The app builds and launches in debug (`flutter run` from `mobile/`, or "Fincy (debug)" in VS Code).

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

## Classification
- [ ] Each priority level (rules, merchant, UPI mapping, user history, ...) is tested in isolation.
- [ ] A user correction overrides everything and persists.
- [ ] P2P recipients move from ask, to suggest, to auto only after the threshold is met.
- [ ] Provenance is recorded for each classification.

## Android (real device, not just emulator)
- [ ] SMS permission granted, denied, "don't ask again", and revoked from settings mid-use.
- [ ] Notification access enabled and disabled.
- [ ] Live SMS is processed while the app is in the foreground, in the background, swiped away, and after a device reboot.
- [ ] Doze or battery saver enabled, plus OEM battery optimisation (Xiaomi, Oppo, Vivo, Samsung).
- [ ] Historical scan: interrupted mid-way (kill app), then resumes from the cursor without duplicates. A failure in the middle of a page is retried, not skipped.
- [ ] Revoking consent disables the receiver component (no broadcast arrives) and purges the queue.
- [ ] With `HEADLESS_DRAIN_ENABLED` off, the queue drains and catch-up runs on the next app open.
- [ ] A headless write refreshes an open UI (`ledgerChangedElsewhere`).
- [ ] RCS: do target banks' alerts arrive via `SMS_RECEIVED` and the SMS store?
- [ ] Large inbox (10k+ SMS): scan time, memory, and no ANR.
- [ ] Dual-SIM device.
- [ ] Minimum supported Android version and the latest version.

## Privacy and security
- [ ] Logs, crash reports and analytics contain no SMS text, OTPs or full account numbers. Grep the logcat output.
- [ ] Network traffic (proxy) shows no raw SMS uploaded.
- [ ] Data export contains the user's data. Delete removes it locally and on the backend.
- [ ] Consent revocation stops ingestion immediately.

## UI (widget tests)
- [ ] Onboarding flow, including the permission-denied path.
- [ ] Dashboard with no data, little data, and lots of data.
- [ ] Correction flow updates the category and future suggestions.
- [ ] Amounts are displayed in Indian format (`₹1,00,000`).

## Before release
- [ ] Release build (`flutter build appbundle`) works, with obfuscation and minification checked.
- [ ] Google Play SMS permission declaration and Data Safety form are reviewed.
- [ ] Migrations are tested on a DB from the previous version.
