# Missed money: notification fix, money received by hand, balance gaps, statement import

Date: 2026-12-13. Branch: `feat/missed-money`. Decisions: #192-#194.

## Intent

On 2026-12-13 the owner received ₹480 in their slice account. The bank sent no SMS and no email. The slice app posted a "received ₹480 from …" notification, and Notification access was on, but Fincy missed it. The owner asked for four things, built together:

1. **Fix the miss.** Fincy must read money-received notifications from the apps it already listens to, slice included.
2. **Add money received by hand.** The Add page only records spend today.
3. **Balance-gap notice.** Bank SMS quote the available balance. When two balances of one account do not add up with the payments Fincy saw between them, tell the user that money may have come in (or gone out) unseen, and notify them.
4. **Bank statement PDF import.** The user picks a statement PDF. Fincy reads it on the phone, matches its rows with the ledger, and adds the rows it was missing.

Why: automatic tracking is the core promise (PROJECT_OVERVIEW principle 1). A silent miss makes every total wrong, and the user cannot see that anything is missing. Item 1 closes the hole that caused this miss. Item 3 detects misses no source reports. Items 2 and 4 let the user repair them.

## Root cause of the miss (verified)

- slice (`indwin.c3.shareapp`) is on the notification allowlist (`mobile/assets/parser/bundle.json` `notificationApps`) but has no notification template. Its text goes to the generic reader.
- The generic reader's amount pattern is `\b(?:rs\.?|inr|₹)…` (`packages/fincy_engine/lib/src/parse/generic.dart:43`). `\b` cannot match before `₹`, which is not a word character, so a `₹480` amount is never found. `readGeneric` returns null and the outcome is `Unknown(noTemplate)`: a `source_events` row and no transaction. A probe ran 7 plausible slice wordings through `Parser.parseNotification`. All 7 came back `Unknown`. `Rs 480` reads; `₹480` and `₹ 480` do not. This is the "generic reader does not read a bare ₹ amount" item parked in STATUS.
- Even when read, a generic reading counts only with the user's account ending (`genericCountsAlone`, #166). App notifications almost never carry one, so the row would wait in review.
- Notifications are not re-parseable (#6). The missed ₹480 itself cannot be recovered by a fix. The user adds it by hand (item 2), and the balance gap (item 3) points at it.

## Goals

### A. Notification and generic reader fix
- The generic amount pattern reads `₹480`, `₹ 480`, `₹1,00,000.50`, as well as `Rs`/`INR` forms (SMS, email and notifications alike).
- slice gets notification templates for received and paid money, marked `verified: false` like the other app templates: "received ₹X from Y", "₹X received from Y", "Y sent you ₹X", "paid ₹X to Y", "sent ₹X to Y". The bundle version goes up. Old SMS are then re-read once, and their balances get filled (see C).
- A generic reading **from a payment-app notification** counts without an account ending when the direction is known and it names a payee, a UPI id or a reference. The listed app stands in for the account. SMS and email keep #166 unchanged. *(Claude's call. It refines #166 for notifications only. Without it, a slice credit would still sit in review and the owner's case would stay "missed" in the totals.)*

### B. Money received by hand
- The Add page gets a **Spent / Received** switch at the top (spent by default). Received shows the income categories (`kIncomeCategories`, #165) in place of spend categories, and its default is "From friends & family".
- The Add page gets a **date** row that opens the app's own calendar picker (the splits picker, #186: no future days). Today it records only "now".
- The engine replaces `addManualExpense` with one `addManualEntry(amount, occurredAt, label, direction, category, {bank, accountLast4})`. A credit is stored as a credit with its income category written as a user decision (`setCategory` rules); a debit keeps today's behaviour. `bank`/`accountLast4` are set only when the entry repairs a balance gap (C), so the gap closes.
- Routes: `Routes.add` takes optional query parameters `dir`, `amount`, `at`, `bank`, `acct` so the gap notice can open it prefilled.

### C. Balance-gap notice
- **Store balances.** A parsed event that quotes a balance (`balanceIn`, the "Avl Bal / available balance" phrase only; card limits are never a balance) and names an account ending stores `balance_paise` on its `source_events` row (schema v14). Statement rows (D) store their balance too.
- **Detect.** For each account (bank + account ending, compared by suffix), take the events with a balance in time order. Between two neighbours S1 (balance b1) and S2 (balance b2), expected = b1 + credits − debits of every ledger row on that account after S1 up to and including S2's own row. All classes count, including self-transfers, card bills and excluded rows, because the money moved either way. gap = b2 − expected.
  - A gap of zero is fine. A row on the same bank with no account ending (an app notification) whose signed amount equals the gap explains it.
  - If a gap is followed straight away by the opposite gap (b3 repairs it), both are ordering noise and neither is shown.
  - Only gaps of at least ₹1, whose S2 falls in the last 90 days, are shown. *(Claude's call.)*
  - A positive gap reads "₹480 more in slice ••1234 than Fincy saw. Money received?" A negative gap reads "₹480 less … Money spent?"
- **Show.** Home shows one notice under the existing notices (the `_NoticeBanner` pattern), for the newest open gap: the amount, the account, the window ("between 12 Dec, 3:10 pm and 13 Dec, 9:02 am"), and buttons **Add it** (opens Add prefilled: direction from the sign, amount, date = S2's time, bank and account) and **Not now** (hides that gap for good). With more than one open gap, a "+N more" link opens a **Balance checks** page that lists every open gap with the same actions plus **Import statement**.
- **Dismiss.** A dismissed gap is stored by (account, S1 event id, S2 event id) in a new table `balance_gap_dismissals`. A gap closes by itself once a row added later (by hand, from a statement or a late notification) explains it.
- **Notify.** While payment alerts are on, a newly found gap posts one notification: "Fincy noticed ₹480 more in slice ••1234 · Tap to check". Tapping it opens the Balance checks page. "Hide amounts in alerts" and the lock-screen rule apply (REVIEW_CHECKLIST: the lock screen shows no amount). Android posts it through a new Pigeon method. On iOS the method is a no-op, like every payment alert today (`postPaymentAlerts` is "iOS: no-op"); iPhone users see the Home notice.

### D. Bank statement PDF import
- **Entry points:** Settings › Import (both platforms; today it is an Android-only placeholder) and **Import statement** on the Balance checks page.
- **Flow:** pick a PDF (system file picker) → if it is locked, ask for the password (a text field, never stored, cleared on leave; wrong password asks again) → read the text of every page on the phone → show a preview: the bank and account found (editable), the period, the row count, "N already in Fincy · M new · K could not be read" → **Add M payments** → a summary snack.
- **Reading rows (engine, pure Dart).** Statements differ by bank, so the reader does not depend on the layout. A row starts with a date (dd/mm/yyyy, dd-mm-yy, dd MMM yyyy, dd-MMM-yy). Its amounts are the numbers with two decimals at the line's end, and the last of them is the balance. Lines without a date continue the previous row's description. The direction and amount come from the change in balance from the previous row. The first row uses the "Opening balance" line when there is one, otherwise a Dr/Cr marker, otherwise it is only an anchor. A row whose amount does not equal the balance change cannot be read and is not added. If fewer than half the rows check out, the import stops with "Fincy couldn't read this statement".
- **Account and bank:** the account ending comes from the header (the generic `_account` pattern) and the bank from bank names in the bundle. The user can correct both on the preview.
- **Matching (set-based, idempotent):** a statement row matches a ledger row on the same account (or a ledger row with no account on the same or an unknown bank), with the same direction and amount, dated within ±1 IST day. A 12-digit UTR in both is a strong match. Matching is one-to-one, closest date first. Matched rows change nothing.
- **Adding:** each unmatched row becomes a `source_events` row on a new channel `statement` and a transaction. Its time is the date at 12:00 IST (statements carry no time). The payee is read from the description by the generic payee patterns (UPI/…/NAME, "to …", "from …"). The balance is stored. Its `externalId` is an HMAC of (account, date, amount, direction, balance, position within the day), so importing the same statement twice adds nothing. Statement rows never join the cross-channel merge (their date has no time). The import does its own matching.
- **Privacy:** the PDF is read from the picker's file and never copied into app storage. Neither the extracted text nor the password is stored or logged (log counts only). Statement-derived rows stay on the phone and are never synced, like Gmail rows (#110). *(Claude's call.)* "Source" on a statement row reads "Bank statement".
- **Free.** Import is a way of getting data in, not an analysis feature. *(Claude's call.)*
- **Scanned PDFs** (no text layer) say "This PDF is a scan. Fincy can read only statements downloaded from your bank."

## Non-goals

- CSV/XLS statements, OCR of scanned PDFs, email-attached statements fetched automatically.
- Verified per-bank statement layouts (the reader is generic; per-bank tuning follows real samples).
- Recovering notifications already dropped (#6).
- Account Aggregator.

## Anti-goals

- A balance gap from a misread balance. Only the balance phrase counts, never a limit, an outstanding amount or the payment amount. When a balance equals the payment amount, the payment is rejected (#88) and no gap is computed from that event.
- A statement import that doubles payments. Matching is one-to-one, and re-imports are idempotent.
- Any statement text, PDF, or password left on the phone or sent anywhere.
- A notification that shows an amount on the lock screen.

## Approaches considered

- **Notification fix.** (1) Add only slice templates. This fixes slice but leaves every other `₹` generic reading broken. (2) Fix the generic `₹` pattern and add templates. **Picked**: (2) fixes the cause and the case.
- **Gap detection.** (1) Compare each balance with the previous one only. (2) A running chain per account with the repair rule. **Picked**: (2). (1) would flag every out-of-order SMS pair.
- **Statement reading.** (1) Per-bank layout templates. (2) A generic row reader that checks itself against the running balance. **Picked**: (2). No real statement samples exist yet, and the balance check rejects misreads instead of importing them.
- **PDF text.** `pdfrx` (PDFium, BSD-3; Android and iOS; password support; `PdfDocument.openFile` + `page.loadText()`, Context7 checked 2026-12-13) over `syncfusion_flutter_pdf` (commercial licence). File picking with `file_selector` (flutter.dev; Android SAF, iOS document picker; no storage permission) over `file_picker`.

## Left to the builder

- Where the generic payee reader is shared between SMS and statements (reuse `readGeneric`'s payee patterns, no copy).
- Exact copy for strings (ARB), following the copy given here.
- How the Balance checks page reuses the transaction row and notice widgets.

## Owner to check after the build

- The three Claude's calls above (notification count rule, the 90-day / ₹1 gap limits, statement rows on phone only, import free).
- A real slice notification and a real statement PDF on the phone (the templates and the row reader are untested against real text).
- Play Data safety and the privacy policy: "files you choose" (statement PDFs) read on the device.
