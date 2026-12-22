# Full audit, 2026-12-22

An audit of the app, engine, native code and backend on `main` (`ea5c9c46`) by eight read-only reviewers, one per area. The findings were then merged, deduplicated and re-checked. The audit itself changed no code; ticked tasks are fixed on `main`.

Tick a task when its fix is merged. Delete this file when every task is done or moved to `STATUS.md`.

**Proof** says how far each finding was checked:

- **Ran**: reproduced by running the real parser and gate on the message.
- **Read**: the reviewer's claim was checked a second time in the code.
- **Reviewer**: found by one reviewer reading the code; reproduce it with a failing test before fixing.

**Size:** S is under half a day of human work, M is about a day or two, L is more.

## 1. Fix first: wrong money, lost data, privacy

| Done | # | Problem | Where | Fix | Size | Proof |
|---|---|---|---|---|---|---|
| [x] | 1 | SBI UPI debits ("debited by 250.0", no currency) and Union Bank alerts ("Rs:500.00") never reach the parser. The phone's gate drops them, so these payments are missing. The corpus test skips the gate, so CI is green. | `mobile/assets/parser/bundle.json` `gate.currency`; `IngestGate.kt` | Widen the gate pattern, bump the bundle so old SMS are re-read, test that every `parsed` corpus message passes the gate | S | Ran |
| [x] | 2 | The generic reader stores "erence" or "number" as the bank reference ("UPI Reference number 6345…"). Payments with the same amount, direction and fake reference merge into one, even months apart. | engine `parse/generic.dart` `_reference`; `reconcile/` | Require a digit and a word boundary, limit the reference match in time, repair rows already merged | M | Ran |
| [x] | 3 | A USD card alert is saved as a spend equal to the available credit limit (₹1,19,324.52 in the test). | engine `parse/generic.dart` `_notThePayment`, `_transactionAmount` | Skip limits worded "limit on your card is", refuse a reading when the payment is in a foreign currency | S | Ran |
| [x] | 4 | "123456 is SECRET OTP for txn of INR 500…" counts as a ₹500 payment. In a bank app notification, the code is also written to the queue file. Confirm the wording on a real SMS. | `bundle.json` `classifier.otp` | Allow filler words before "OTP"; never count a message with a code, "OTP" and no completed verb | S | Ran |
| [x] | 5 | Saving a hand-added entry while messages are being classified can deadlock the database. Everything hangs until the app is killed, and the entry is lost. The window is a few milliseconds. | engine `engine.dart` `addManualExpense`, `addManualIncome` | Reclassify after the transaction, not inside it | S | Read |
| [ ] | 6 | Settle up from Overview is saved outside any group. The group still shows the debt, blocks leaving, and invites a second payment. | `splits/person_page.dart`, `settle_page.dart`; backend `splits.service.ts` | Allocate the amount across the person's group parts in one transaction; keep people with open parts visible | M | Read |
| [ ] | 7 | If the server saves but the reply is lost, "Try again" creates a second split or settle-up. | `api_client.dart`, `split_form.dart`, `settle_page.dart`; backend `createSplit`, `createSettlement` | Send one client id per form, unique on the server | M | Read |
| [x] | 8 | Statement import adds debit-card payments a second time, because the SMS carries the card ending and the statement the account ending. | engine `statement/statement_import.dart`, `reconcile/cross_channel.dart` | Match card rows of the same bank by card ending in the narration, or by amount and day | M | Read |
| [x] | 9 | Overdraft statements import with every direction reversed (withdrawals become income). | engine `statement/statement_reader.dart` | Use the balance's Dr/Cr mark; reject rows whose marks disagree | S | Read |
| [ ] | 10 | Clubbing a linked group that holds a split or settled payment gives a wrong total. | engine `pipeline/classify_all.dart`, `engine.dart` `clubGroup`, `editGroup` | Keep split and settled payments out of groups; repair existing clubs | M | Read |
| [x] | 11 | A card bill counts as spend on top of the card purchases when the bank debit does not name a known card-bill payee (for example `cred.club@axisb`). | engine `classify/transfers.dart`; `merchants.json` | Let a card-bill credit claim the matching bank debit; add the hint | M | Read |
| [ ] | 12 | After an account switch, the bell shows the previous user's payments until the app restarts. | `mobile/lib/features/inbox/inbox_store.dart` | Tie the inbox to the signed-in user | S | Read |
| [ ] | 13 | If the app is killed during an account switch, the new user can open the old user's ledger. | `sign_in_controller.dart`, `initial_auth.dart` | Compare the session's user with the data owner at start; wipe or sign out on a mismatch | M | Read |
| [x] | 14 | Tapping a split notification opens the split over the lock screen. A tapped payment notification loses its page after unlock. | `mobile/lib/app/app.dart`, `push.dart`, `auth_redirect.dart` | Hold the target while locked, open it after unlock | M | Read |
| [x] | 15 | "Sign out of all devices" leaves split notifications (names, amounts) going to a lost phone. | backend `auth.service.ts` `logoutAll` | Delete the user's push tokens in the same transaction | S | Read |
| [x] | 16 | The app says splits stay on the phone. They, their notes and photos are on the server. | `app_en.arb` `privacyBody`, `helpFaq2A` | Correct both texts and check the Play Data safety form | S | Read |

## 2. Release blockers

| Done | # | Problem | Where | Fix | Size | Proof |
|---|---|---|---|---|---|---|
| [ ] | 17 | Android takes a payment but Premium stays off if the app closes or the server is unreachable before verification. Nothing retries; Play then refunds after 3 days. | `mobile/lib/app/premium/purchase_controller.dart` | Restore quietly at start and resume on Android; also grant from the Google webhook | M | Read |
| [x] | 18 | A failed store launch leaves Buy and Restore disabled until restart. | `in_app_store_service.dart` | Treat a `false` launch result as an error | S | Read |
| [ ] | 19 | On iPhone, a second Fincy account on the same Apple ID pays and never gets Premium. | backend `billing/service.ts` | Move the subscription when the old owner is deleted or the old period has ended | M | Read; Apple's id reuse is from our docs |
| [x] | 20 | Token refresh is limited to 5 a minute per IP address. Users behind one mobile carrier address block each other. | backend `auth.routes.ts` | High IP limit for refresh, keep the device limit | S | Read |
| [ ] | 21 | Release builds are signed with the debug key. Play rejects them, and testers cannot update later without losing their ledger. | `mobile/android/app/build.gradle.kts` | Use `key.properties`; fail the release build without it. The owner creates the key | S | Read |
| [ ] | 22 | The iOS app cannot compile: `PaymentAlerts.swift` is not in the project, and iOS 14 calls target iOS 13. | `ios/Runner.xcodeproj` | Add the file, raise the target. Needs a Mac with Xcode to confirm | S | Read |
| [x] | 23 | The backend can start unsafely: no `NODE_ENV` means dev mode and sandbox purchases, and missing Firebase, Play or entitlement keys only fail later. | backend `config.ts` | Require them at start in production | S | Read |
| [ ] | 24 | A PostgreSQL restart can crash every backend instance (no error listener on the rate-limit pool). | backend `app.ts` | Add the listener | S | Read |
| [ ] | 25 | Referral months can be farmed by deleting and re-creating a Google or Apple account. | backend `referrals.service.ts` | Hash the provider's own user id; consider a cap | S | Read; the new Firebase id is an assumption |
| [x] | 26 | An interrupted database upgrade can leave the ledger unopenable. | engine `store/database.dart` | Run the steps in one transaction; add a column only when absent | S | Read |

## 3. Features that work wrongly

| Done | # | Problem | Where | Size | Proof |
|---|---|---|---|---|---|
| [x] | 27 | Changing one hand-added entry changes every entry with that label, and later entries ignore the picked category. | `engine.dart` `addManualExpense`; `add_expense_page.dart` | M | Read |
| [ ] | 28 | "Always for this payee" does not change the payment being corrected if it was sorted "just this" before. | `transaction_page.dart`, `answer_today.dart`, `upsertRule` | S | Read |
| [ ] | 29 | Undo on a Today card removes the earlier rule or choice instead of restoring it. | `answer_today.dart` | M | Read |
| [x] | 30 | Insights crashes when the month's only spend or income counts as ₹0. | `insights/breakdown.dart`, `category_breakdown.dart` | S | Read |
| [ ] | 31 | A budget cannot be removed. | `features/budgets/` | S | Read |
| [ ] | 32 | CSV export writes the counted share, not the bank amount. | `profile/ledger_csv.dart` | S | Read |
| [x] | 33 | False "money went out unseen" notices: debit-card spends, SBI's two bank names, several payments with no account. | engine `reconcile/balance_gaps.dart` | M | Read |
| [ ] | 34 | Tapping the balance notice never opens Balance checks. | `ScanLaunch.kt`, `scan_to_pay.dart` | S | Read |
| [ ] | 35 | Two unrelated payments of one amount within 30 minutes are hidden as a self-transfer, even with different names. | engine `classify/transfers.dart` | M | Read |
| [ ] | 36 | Two payments with different references merge across SMS and email. Do #2 first. | engine `reconcile/cross_channel.dart` | S | Read |
| [x] | 37 | "Rs 500," is not read: the comma after the amount breaks it. | engine `parse/generic.dart`, `domain/money.dart` | S | Ran |
| [ ] | 38 | Recurring lists any frequent payee (a daily ₹20 chai shows as ₹20 a month). | engine `recurring/recurring.dart` | S | Read |
| [ ] | 39 | Closing the split drawer or settle page while saving loses the link to the payment. | `split_form.dart`, `settle_page.dart` | S | Read |
| [ ] | 40 | A member who deletes their account with an open balance locks the group. | backend `splits.service.ts` | M | Read |
| [ ] | 41 | A fully settled person shows "Not found"; their history cannot be reached. | `person_view.dart`, `person_page.dart` | S | Read |
| [ ] | 42 | Your share goes stale when someone else edits or deletes a split and you do not open the push. Include the "Split link race" from `STATUS.md`. | `push.dart`, `split_detail_sheet.dart` | M | Reviewer |
| [ ] | 43 | A person saved as "not on Fincy" stays blocked after joining. | `add_person_sheet.dart`, `split_request.dart` | M | Reviewer |
| [ ] | 44 | Someone who settled and left a group can be put back in debt without being told. | backend `splits.service.ts` | M | Reviewer |
| [ ] | 45 | A share larger than the payment is not linked, or keeps the old share. | `engine.dart` `setSplitShare`, `split_link.dart` | S | Read |
| [ ] | 46 | A second payment notification with the same key is deleted unread. | `NotificationQueue.kt`, `notification_ingest.dart` | S | Read |
| [ ] | 47 | Picking a contact or photo from the Split popup closes it and loses the split. Needs a phone check. | `AndroidManifest.xml` (`noHistory`) | M | Read |
| [ ] | 48 | A group swipe can confirm a payment when the app starts cold (#170, #172). | `AlertAcceptReceiver.kt`, `SwipeSettleWorker` | M | Reviewer |
| [ ] | 49 | A closed engine can keep the ingest lease; new payments stop until the app restarts. | `IngestLease.kt` | S | Read |
| [ ] | 50 | A lost reply to a token refresh signs the user out. | backend `auth.service.ts` `refresh` | M | Read |
| [ ] | 51 | One key store read error replaces the device id, which signs the user out. | `session_store.dart` `DeviceId` | S | Read |
| [ ] | 52 | After account delete, a failed Play cancel or Firebase delete is never retried, so the user may keep being charged. | backend `me.routes.ts`, `account-deletion.ts` | M | Read |
| [ ] | 53 | Linked groups and patterns do not catch up after a background read. | `catch_up.dart`; engine `flushClassify` | S | Read |
| [ ] | 54 | Old payments lose their category when a confirmed pattern drifts. | engine `classify_all.dart` `_driftedRow` | M | Reviewer |
| [ ] | 55 | Camera photos may carry GPS location to other group members. | `system_photo.dart`; backend `files.service.ts` | S | Reviewer |

## 4. Smaller problems

| Done | # | Problem | Size | Proof |
|---|---|---|---|---|
| [ ] | 56 | Transactions: "Last month" shows the current month's ring; an income chip shows "₹0, 0 payments" | S | Reviewer |
| [ ] | 57 | Linked review keeps stale cards and drops a card when saving fails | S | Reviewer |
| [ ] | 58 | Group history can spin forever; group rows show the date added, not spent | S | Reviewer |
| [ ] | 59 | Two edits at once can save a split whose shares do not add up | S | Reviewer |
| [ ] | 60 | Save more counts one payment in several tips, so the headline is too high | M | Reviewer |
| [ ] | 61 | 3 and 6-month averages count months before the ledger began as ₹0 | S | Read |
| [ ] | 62 | Profile says "this month" about last month; the milestone count disagrees with "Payments tracked" | S | Reviewer |
| [ ] | 63 | Sign-out text promises payments come back; hand-added entries and statement imports do not | S | Read |
| [ ] | 64 | "Share category votes" does nothing: hide it until built | S | Read |
| [ ] | 65 | The UPI registry accepts `health`, which #20 rules out. Not reachable from the app yet | S | Read |
| [ ] | 66 | Switching off the alert channel in Android does not stop background reads | S | Reviewer |
| [ ] | 67 | A background read can run before the SMS is in the inbox | S | Reviewer |
| [ ] | 68 | One failed read stops the "settled" stream until restart | S | Read |
| [ ] | 69 | A background read can write rows back after a sign-out wipe | M | Reviewer |
| [ ] | 70 | A generic card-bill receipt can count as income | S | Reviewer |
| [ ] | 71 | Statement rows with "-", signs or "(Dr)" are dropped without being reported | S | Reviewer |
| [ ] | 72 | iPhone: "Open settings" does nothing; the statement copy may stay behind; two lock prompts can race | S | Reviewer |
| [ ] | 73 | Alerts fire for entries the user just typed in | S | Reviewer |
| [ ] | 74 | A new custom category does not sort matching payees until later | S | Reviewer |
| [ ] | 75 | Wrong strong shop words: POWERHOUSE, HOSPITALITY CARE, SOFTWARE | S | Reviewer |
| [ ] | 76 | Polish: budget daily allowance skips today, Compare drops late days, CSV needs a BOM for Excel, "kept -40%", lower-case payee in the subscription tip, stale "last synced", Undo in Full view does not bring the card back, dismissed SMS prompt reads as denied | M | Reviewer |
| [ ] | 77 | The daily billing check loads every purchase at once and may outlive its job | S | Reviewer |

## 5. Improvements worth doing

| Done | # | Improvement | Size |
|---|---|---|---|
| [ ] | 78 | An optional name and note on hand-added entries, so they are not all called "Food" (with #27) | M |
| [ ] | 79 | Undo after "Change category" on the transaction page | S |
| [ ] | 80 | Search by category name | S |
| [ ] | 81 | One shared ledger read for all screens: up to four full rebuilds per tap today on a large ledger | M |
| [ ] | 82 | An ICICI card SMS template and more SBI sender codes, checked against real SMS | S |
| [ ] | 83 | Read notifications already showing when the listener connects | S |
| [ ] | 84 | Hide amounts in the app switcher when app lock is on (already in `STATUS.md`) | S |
| [ ] | 85 | Start a referral month after the paid plan ends, not during it | M |
| [ ] | 86 | A lock around database migrations at backend start | S |
| [ ] | 87 | Names for former and deleted members in group history; paise in balances | S |

| [ ] | 88 | `npm test` fails on a machine whose default Java is 25 (Gradle 8.14 cannot run on it). Use Java 17 as CI does, or document it | S |
| [ ] | 89 | `npm audit` lists 11 moderate advisories through `firebase-admin` 14.0.0; 14.7.0 clears them | S |
| [ ] | 90 | An email an older version stored with the credit limit as the spend is not corrected: only SMS are read again after an update. Fetch stored generic emails again and take the wrong ones back. Same gap: an email and an SMS of one payment more than 6 hours apart, joined only on a fake reference, become two payments, because the email's real reference is not known | M |

## 6. Found while fixing (2026-12-23)

Seen in reviews of the fixes above; none was reproduced with a test yet.

| Done | # | Problem | Size |
|---|---|---|---|
| [ ] | 91 | After "sign out everywhere", another phone's access token (up to 15 minutes old) can register its push token again (after #15) | S |
| [ ] | 92 | Balances in SMS and email ignore "Dr", so gap checks on an overdraft account may be reversed (after #9, #33) | S |
| [ ] | 93 | A bank message that arrives after a statement was imported can still be counted twice (after #8) | M |
| [ ] | 94 | Restore on Android still acknowledges a purchase the server says another account owns (near #17, #19) | S |
| [ ] | 95 | Two people who record the same settle-up at the same moment can overpay a deleted member; reopening the form after a lost reply starts a new id and can save twice (after #7, #40) | M |
| [ ] | 96 | Part of your own share paid in cash is not counted when the split is larger than the payment (after #45) | M |
| [ ] | 97 | A deletion follow-up job that fails for two weeks raises no alert (after #52) | S |
| [ ] | 98 | Rides drops a payee once it stops being "new" (near #54) | S |
| [ ] | 99 | Custom categories probably export to CSV as internal ids, not names (after #32) | S |

## Decisions for the owner

1. **#19, store review:** production refuses sandbox purchases, and Apple reviews apps with them. Allow a list of reviewer accounts?
2. **#35:** when two payments name different people, count both, or pair them and mark "unsure"?
3. **#44:** block changes that put a departed member back in debt, or notify them and let them settle?
4. **#50:** allow a short grace period for a reused refresh token? `SECURITY.md` §6 currently requires sign-out.
5. **Save more:** a Free user can reveal every locked tip by tapping "Not for me" (#99). Restrict it?
6. **Lapsed Premium:** category budgets keep working. Lock them, or keep them?
7. **#65:** may `investments` stay in the shared registry?

## Suggested order

1. **Reading fixes** (#1-#4, #37): one bundle update, so phones re-read old SMS once.
2. **Engine money fixes** (#5, #8-#11, #27, #30, #33).
3. **Splits money fixes** (#6, #7, #39-#41, #45).
4. **Accounts and privacy** (#12-#16).
5. **Release blockers** (#17-#26), then the rest.

Groups 2, 3 and 4 touch mostly different files, so they can run in parallel. #10 and #45 both touch the split link in `engine.dart`: do them in one group.

## Not covered

No device, emulator or iOS build was run. PDF text extraction, most shared widgets, onboarding page layouts, large text and screen readers were not checked. No timing was measured on a large ledger. Real store, Firebase and Truecaller behaviour was not tested.
