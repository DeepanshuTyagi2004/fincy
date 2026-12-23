# Bank alert emails: senders and formats

**Date:** 2026-12-09 · **Purpose:** find which sender addresses and wordings Indian banks and card issuers use for transaction alert emails, so the bundle's `banks[].emailSenders` and email templates (`ARCHITECTURE.md` §6, `GMAIL_SETUP.md`) rest on evidence. Input to a bundle update; nothing here changes code or decisions.

**Method and limits.** Web research (public GitHub parsers and fixtures, bank security pages, news). It is untrusted data: no bank publishes alert bodies, many bodies are truncated, and some fixtures are author-written. Reddit and forum pages were not reachable. One sample is from the owner's own inbox (slice, 2026-12-09).

## 1. Confidence grades

| Grade | Meaning |
|---|---|
| **confirmed** | Seen in a real mail (author-labelled real, or the owner's inbox), or named by the bank's own page. |
| **likely** | Appears in a working parser or Gmail query, or a bank release, but no real header seen; or a domain inferred from a bank domain move. |
| **guess** | Only in invented or "unverified" lists, or in synthetic fixtures. Never ship an exact guess; match by domain or wait for a real header. |

**The owner's inbox is the final check** (§6). RBI moved banks to `.bank.in` domains in 2025-26 (for example Kotak from 2025-10-31, IDFC and AU websites 2025-10), so old `.com` / `.co.in` senders and new `.bank.in` senders both appear; allow both until real mail shows which one a bank uses.

## 2. Banks and issuers with email evidence

"Samples" says whether wording was found: **real** (verbatim real mail), **partial** (truncated or reconstructed from regexes), **synthetic** (author-written), **none**.

| Bank | Alert senders (grade) | Alert types found | Samples | Notes |
|---|---|---|---|---|
| HDFC Bank | `alerts@hdfcbank.net` (confirmed; legacy, seen Dec 2025), `alerts@hdfcbank.bank.in` (confirmed; real mail 2026-06 and 2026-10), `nachautoemailer@hdfcbank.net` (likely; NACH/mandate), `alerts@hdfc.bank.in` (guess) | UPI debit and credit, card UPI, credit card purchase and reversal, debit card POS and ATM, NEFT/IMPS/RTGS, NACH debit | real (UPI, CC, NEFT credit); card and ATM partial | Subjects: "You have done a UPI txn. Check details!" (also card UPI), "View: Account update for your HDFC Bank A/c", "Alert : Update on your HDFC Bank Credit Card", "A payment was made using your Credit Card". Amount `Rs.1234.00`, `Rs 1,234.50`, `INR` in NEFT/IMPS. Many mails open with a promo line. Statement senders (`hdfcbanksmartstatement@hdfcbank.bank.in`, `emailstatements.cards@hdfcbank.net`) are not alerts. Source: https://github.com/DroidNinja/finos-public/blob/main/docs/ctx/email.md, https://github.com/HiteshPranav267/hdfc-finance-tracker/blob/main/examples/example_mails.txt |
| ICICI Bank | `credit_cards@icicibank.com` (confirmed), `credit_cards@icici.bank.in` (confirmed; from about 2026-04), `customernotification@icici.bank.in` (confirmed), `customernotification@icicibank.com` (likely), `Prepaidcards@icicibank.com` (likely), `alerts@icicibank.com`, `customercare@icicibank.com` (guess; one older source ties `customercare@` to iMobile alerts) | credit card purchase, refund and payment received, prepaid card purchase, NEFT/IMPS, savings UPI debit, ATM | real (cards, NEFT); savings debit and credit only synthetic | Savings alerts from `customernotification@`, cards from `credit_cards@`. Subjects "Transaction alert for your ICICI Bank Credit Card", "Merchant credit refund on your ICICI Bank Credit Card". Amounts `INR 1,234.50` (cards), `Rs. 10000.00` (NEFT/IMPS). ICICI's own page lists no alert sender. Source: https://github.com/avamsi/expenses/blob/main/expenses.ts, https://github.com/shanbit200/expense_report_dashboard/blob/main/test_parsers.py |
| Axis Bank | `alerts@axis.bank.in` (confirmed; named on Axis's own page), `alerts@axisbank.com` (confirmed; older), `AxisBank.Alerts@axis.bank.in` (confirmed; NEFT), `transaction.alert@axisbank.com` (likely; old card format), `cc.alerts@axisbank.com` (likely) | UPI debit and credit, savings debit and credit, NEFT, credit card purchase and reversal, ATM | real | Axis says transactional mail moved from `axisbank.com` to `axis.bank.in`; allow both. Subjects carry the amount: "INR {amt} was debited from your A/c no. XX{last4}". Mails are HTML tables (label and value on separate lines after text extraction). Not found: debit card POS, IMPS, UPI credit. `cc.statements@axis.bank.in` is statements. Source: https://application.axis.bank.in/Webforms/axis-support/Blogs/identify_genuine.aspx |
| Kotak Mahindra (incl. 811) | `no-reply@kotak.com` (confirmed; one 811 UPI sample), `BankAlerts@kotak.com`, `creditcardalerts@kotak.com` (likely), domains `kotakalert.bank.in`, `kotak.bank.in` (likely; Kotak release 2025-11-05), `alerts@kotak.com` (guess) | UPI debit and credit, credit and debit card, NACH, debit card refund | one real, rest partial | Weakest area. Mostly SMS. Match by domain (`kotak.com`, `kotak.in`, `kotak.bank.in`, `kotakalert.bank.in`) until real headers are seen. Source: https://fintechbiznews.com/lenders-banks/now-type-kotakbankin |
| IDFC FIRST | `@idfcfirstbank.com` (likely; working Gmail query), `transaction.alerts@`, `alerts@`, `noreply@idfcfirstbank.com` (guess), `@idfcfirst.bank.in` (guess) | credit card "Debit Alert", savings UPI | synthetic and partial | Subject "Debit Alert: Your IDFC FIRST Bank Credit Card". Savings alerts by email not found. Domain move 2025-10-31 may or may not apply to mail. Source: https://github.com/pritam-gembali/passbook/blob/main/cards.gs |
| IndusInd | `indusind_bank@indusind.com` (confirmed), `creditcard.estatements@indusind.com` (likely; statements), `alerts@indusind.com`, `transactionalert@indusind.com` (guess) | UPI debit and credit, ATM, credit card | partial (truncated) | One repo only. NEFT/IMPS and debit card POS not found. Source: https://github.com/shanbit200/expense_report_dashboard/blob/main/test_parsers.py |
| State Bank of India | `cbssbi.cas@alerts.sbi.co.in` (confirmed; NEFT credit), `donotreply.sbiatm@alerts.sbi.co.in` (likely; debit card POS), `.bank.in` twins (likely or guess), any `*.sbi.co.in` subdomain (likely) | debit card POS, NEFT credit | real (those two) | SBI sends SMS for UPI, IMPS and ATM; no real savings UPI email found. Source: https://github.com/Riktam-Santra/local-UPI-Tracker, https://sbi.bank.in/web/personal-banking/cyber-security |
| SBI Card | `onlinesbicard@sbicard.com` (likely), `donotreply@sbicard.com` (likely), `Statements@sbicard.com` (statements), `offers@offers.sbicard.com` (marketing, never an alert) | credit card purchase, forex purchase, e-mandate debit | real-ish, consistent across repos | Wording `Rs.X spent on your SBI Credit Card ending NNNN at MERCHANT on DD/MM/YY`; UPI-on-card spends say "via UPI (Ref No. ...)". No reference number otherwise. Domain still `sbicard.com`. Source: https://github.com/Suman-Jaiswal/pft-backend, https://github.com/ashwin-portfolio/personal-finance-tracker |
| Bank of Baroda (BOBCARD) | `@bobcard.co.in`, `@mybobcard.co.in` (likely) | credit card purchase | partial | Only BOBCARD, a subsidiary. The bank's savings alerts are SMS (see §3). Source: https://github.com/nousonworktechnologies/kredme-review |
| Canara Bank | `canarabank@canarabank.com` (confirmed; widely observed) | UPI debit and credit, IMPS, NEFT credit, debit card, ATM, net banking, credit card | real | Email covers UPI payments that Canara SMS omits. SMS since 2026-06 says "Dr."/"Cr.", email still says DEBITED/CREDITED. Source: https://github.com/amanm-sudo/Expense-tracker-app (docs/GMAIL_BANK_EMAIL_IMPORT.md) |
| Union Bank of India | `noreplyubi-txn@ubi.bank.in` (confirmed; seen 2026-11) | UPI debit, IMPS/NEFT/RTGS debit | real | Debit alerts only; credit emails not observed. Source: same Canara/Union repo. |
| slice (slice small finance bank) | `noreply@slice.bank.in` (confirmed; owner's inbox 2026-12-09), `help@slice.bank.in` (footer and support; not an alert sender), domain `@slice.bank.in` (likely) | UPI debit | real (owner's email) | See the owner sample below. Old `sliceit.com` addresses are guesses. Credit and card emails not seen. Source: owner's inbox; domain move https://github.com/DrftingWood/credit_cards_india/blob/HEAD/docs/slice-audit.md |
| American Express India | Amex's own list of genuine domains (confirmed): `@americanexpress.com`, `@aexp.com`, `@welcome.aexp.com`, `@aexpfeedback.com`, `@americanexpress.co.in`, `@email.americanexpress.com`, `@welcome.americanexpress.com` | real-time purchase alerts (Amex page) | none | Wording not found. Domain list is for phishing checks, not a proof of alert sender. Source: https://americanexpress.com/in/security/protecting-yourself/phishing |
| Federal Bank | `@federalbank.co.in` (likely), `@federal.bank.in` (likely; new domain) | "Instant Transaction Alerts" by email (bank page) | none | Needs branch enablement; no sender or text published. Source: https://www.federal.bank.in/fed-email-alert |
| AU Small Finance Bank | `aucreditcard.alerts@aubank.in`, `creditcards.alerts@aubank.in` (likely; one repo config), `@au.bank.in` (guess; site moved Oct 2025) | credit card alerts | none | No wording found. `customercare@aubank.in` is support. Source: https://github.com/sanchit339/FinTracker/blob/main/server/config/gmail.ts |
| RBL Bank | `RBLAlerts@rblbank.com` (likely; card), domain `@rblbank.com` (confirmed official), `@rbl.bank.in` (likely) | card swipe, account credit | subject only | Subjects "E-alert from RBL Bank Account Credited" and "Alert: Your Edition Classic Card has just been swiped". RBL warns of lookalikes `rbibank.com`, `rblbanks.com`. Source: https://www.rbl.bank.in/blog/banking/safe-banking/tips-for-identifying-genuine-bank-communications |
| Yes Bank | `alerts@yesbank.in`, `alerts@yes.bank.in` (likely; one Gmail query) | credit card | partial regex | Subject "Yes Bank - Transaction Alert". Source: https://github.com/pritam-gembali/passbook/blob/main/cards.gs |
| IDBI Bank | none found (`customercare@idbi.co.in` is support) | debit/credit alerts above Rs 5,000 by SMS and email (bank page) | none | Sender and text not published. Source: https://idbibank.in/idbi-bank-account-alerts.aspx |
| Indian Bank | `@indianbank.co.in`, `@indianbank.net.in` (likely), `@indianbank.bank.in` (confirmed domain, not alerts) | alerts at Rs 5,000 or a user amount (bank manual) | none | No text found. |
| Citi India | `CitiAlert.India@citicorp.com` (likely), `alerts@in.citibank.com` (likely) | credit card spend | partial regex | Subject "Transaction confirmation on your Citibank credit card". Citi's India consumer business moved to Axis, so this may be stale. Source: https://github.com/Baboooshka/Fiance_tracker |
| Others (cards) | `alerts@cards.sc.com` (Standard Chartered), `do-not-reply@cardinfo.sodexo.in`, `from@cred.club` (CRED bill pay), Niyo (see cashflowy `NiyoCardFilter`) | card alerts, bill pay receipts | none or partial | Single-repo evidence each. Source: https://github.com/shivarya/expense-tracker-scraper, https://github.com/asyncauto/cashflowy |

**Owner sample, slice (2026-12-09, confirmed).** From `noreply@slice.bank.in`; subject "₹40 debited from your slice account"; body "₹X debited from your slice account xxNNNN via UPI." then a table: Transaction date (`dd-Mon-yy`), To (payee), RRN (12 digits). Footer `help@slice.bank.in`, "slice small finance bank". The RRN is the UPI reference, so it reconciles with the bank SMS and the app.

## 3. SMS or app-only issuers

No evidence of per-transaction emails. Do not add senders for these; the SMS path covers them. The [2026-12-23 update](#update-2026-12-23-senders-for-the-remaining-banks-223-226) replaces this advice.

| Issuer | What the research found |
|---|---|
| Jupiter (Federal Bank) | Debit alerts by SMS from "Federal Bank", credits from "Jupiter" (community thread). Only support mail (`cybercare@jupiter.money`). |
| Fi Money (Federal Bank) | Support addresses only (`help@fi.care`); co-brand card statements come from `@federalbank.co.in`. |
| OneCard (FPL) | App and SMS push; support `help@getonecard.app`; statement emails at most. |
| Airtel Payments Bank | Support addresses only (`wecare@airtelbank.com`); assume SMS and app push. |
| Jio Payments Bank | Nothing found. |
| Punjab National Bank | SMS (PNBSMS). No sender or body found; `alerts@pnb.co.in` appears only in invented fixtures. |
| Bank of India | No evidence; treat as SMS-only. |
| Bank of Baroda (savings) | SMS alerts per the bank's FAQ; only BOBCARD sends email (§2). |
| Central Bank of India | RBI requires email alerts where an address is registered, but no sender or sample found. |
| Bandhan Bank | SMS mandatory, email only where registered; `@bandhanbank.com` or `bandhan.bank.in`, no sample. |

## 4. Open-source projects consulted

Used only to learn senders, subjects and wording. **No code was copied.** Formats were re-derived and will be written fresh in the bundle. Check each license before any reuse.

| Project | License | Learned |
|---|---|---|
| https://github.com/pritam-gembali/passbook | MIT | Gmail query and subject per card or bank (HDFC, ICICI, Axis, IDFC, Yes, RBL, Citi, Sodexo) |
| https://github.com/ashwin-portfolio/personal-finance-tracker | MIT | Real HDFC and SBI Card wording; reject signatures; CRED |
| https://github.com/Kushalrock/tabula | GPL-3.0 | Per-bank sender lists (samples synthetic); GPL, so reading only |
| https://github.com/KanveerMadan/Vaulta | MIT | Largest sender list (20 issuers), marked UNVERIFIED by its author |
| https://github.com/gupta-ritik/ExpenseTracker | MIT | Bank sender allow-list, generic regex |
| https://github.com/avamsi/expenses | Unlicense | HDFC, ICICI, Axis card wording incl. reversals |
| https://github.com/okpalindrome/xpens | none stated | HDFC `alerts@hdfcbank.bank.in` with subject (no license: reading only) |
| https://github.com/sanchit339/FinTracker | MIT | HDFC and AU senders |
| https://github.com/asyncauto/cashflowy | Apache-2.0 | 2020 filters, about 30 alert types (HDFC, ICICI, SBI, Yes, Citi, Niyo); old, may be stale |
| https://github.com/shivarya/expense-tracker-scraper | none | Statement senders; ICICI `icici.bank.in` |
| https://github.com/saisaharsh3/Leftovers | MIT | Generic skip and paid word patterns |
| https://github.com/narendran-kannan/expense_tracker | MIT | Synthetic HDFC and IDFC bodies |
| https://github.com/Suman-Jaiswal/expense-tracker | unknown | Statement queries (SBI Card, Axis, ICICI) |
| https://github.com/DroidNinja/finos-public, https://github.com/shanbit200/expense_report_dashboard, https://github.com/HiteshPranav267/hdfc-finance-tracker, https://github.com/amanm-sudo/Expense-tracker-app, https://github.com/Riktam-Santra/local-UPI-Tracker | not recorded | Real-wording samples for HDFC, ICICI, Axis, IndusInd, Canara, Union, SBI |

## 5. Reject list

These kinds share senders with real alerts and must never become transactions. Wording seen in the research:

| Kind | Example wording |
|---|---|
| Declined or failed | "has declined", "transaction is declined", "failed transaction", "payment unsuccessful", "could not be completed"; SBI Card: "Standing Instruction (SI) transaction of USD10.00 ... has been declined basis RBI guidelines" |
| OTP | "is the OTP for", "OTP for transaction", "verification code" |
| Promo | "Get Flipkart e-Voucher on Your SBI Credit Card Spends" (mentions card digits and Rs 5,000 thresholds); a promo line before "Dear Customer" in HDFC mails; "SmartEMI", "eligible for conversion", "reward points", "cashback" |
| Statement | "monthly statement", "e-statement"; senders `hdfcbanksmartstatement@`, `emailstatements.cards@`, `Statements@sbicard.com`, `cc.statements@axis.bank.in` |
| Upcoming e-mandate | "There is an upcoming E-mandate (Auto payment) of INR 149.00 for Youtube. Amount will be debited from your HDFC Bank Credit Card ending 1234 on 01/11/2026" (future debit) |
| Balance | "The available balance in your account ending XX0682 is Rs. INR 9,569.45 as of 29-NOV-25" (subject "View: Account update for your HDFC Bank A/c") |
| Settings and limits | "login PIN", "tap & pay", "transaction limits", "addition/modification of the beneficiary" |
| Amount traps | A figure after "available", "limit", "balance", "outstanding", "due", "minimum", "reward" or "points" is not the payment amount |

## 6. How to check against a real inbox

1. In Gmail search: `from:(<sender>) newer_than:90d`, for example `from:(noreply@slice.bank.in) newer_than:90d`. Also try the bank's domain alone, `from:(@kotak.bank.in)`.
2. Open one alert. Compare the "From" address, subject and body wording with its row above and with the template in the bundle.
3. Note which address differs (old vs `.bank.in`), the amount and date format, and whether a payee and reference are present.
4. Send masked samples (mask account digits, names, UPI ids, amounts may stay) to add them as real samples: sender, subject, body. Then the grade moves to confirmed and the template to `verified: true`.

## 7. Notification formats (payment apps)

Source: owner-captured strings in `podx-bot/askodox` `android/parser-tests/ParserTest.kt` (confidence "likely", names changed by the author). Other repos gave synthetic strings ("guess"). No template here is confirmed, so all are `verified: false`; each carries a `note` saying "askodox owner capture" or "guessed format". The engine reads `title\ntext` joined by a newline.

| App | Formats read | Source |
|---|---|---|
| Google Pay | "NAME paid you ₹250" (title often empty); "You paid ₹299 for Jio recharge"; "Paid ₹N to NAME" / "You paid ₹N to NAME via UPI" | askodox, askodox, guess |
| PhonePe | credit: "NAME sent ₹N to you." (title "Received ₹N"), "sent ₹N to you." (title is initials, no name), "NAME sent you ₹N", "NAME (vpa) has sent ₹N to you", "NAME sent ₹N to your BANK account", "₹N received" + "from NAME"; debit: "Paid ₹N to NAME", "₹N paid for X electricity bill", "Payment of ₹N to BILLER successful", UPI Circle "Payment of ₹N successful by 2283" + "NAME has paid NAME2." | askodox; "Paid Rs. N" form is a guess |
| Paytm | "Received ₹N from NAME on Paytm"; "Electricity bill payment of ₹N is successful"; "Paid INR N to X", "Paid Rs.N to X from Paytm UPI", "You received ₹N from X via UPI Ref N" | first two askodox, rest guess |
| CRED | "paid ₹5,000 to HDFC Bank credit card. payment successful" (`cardPayment`, not spend); "₹N paid to X via CRED UPI" | askodox, guess |
| Amazon Pay | "Your bill payment of ₹N for X was successful"; "₹N paid to X using Amazon Pay UPI" | askodox, guess |
| BHIM | "Payment of ₹N to X is successful" | guess (synthetic fixture only) |
| HDFC app | title "Money Received!", "NAME (vpa) sent you ₹240.00." | askodox |

Never read (tests assert no row): OTP, bill due reminders ("Due date for X", "₹N due on DATE"), collect requests ("requested ₹N from you"), cashback and offers, failed, pending, initiated or processing, refund initiated, balance checks, UPI Circle "has paid" with no amount. Notification templates carry `channels: ["notification"]` and never match SMS or email.

Safety check change: "sent you ₹N" and "sent ₹N to you" now count as credit wording, and "paid ₹N to X credit card" is not a debit verb (so a CRED card bill passes as `cardPayment`).

Gaps: no notification text found for slice, SBI YONO, ICICI iMobile, Axis Mobile or Kotak; they fall to the generic reader (unsure rows). PhonePe titles vary (amount, generic, initials) and the name is sometimes missing, so counterparty may be empty. Paytm for Business has a different package, not listed. Confirm every format on a real device, then mark `verified: true`.

## Update 2026-12-23: senders for the remaining banks (#223, #226)

News reports say banks may stop SMS for electronic payments of ₹500 or less from 2027-01-01 (HDFC 1 January, ICICI 7 January, Axis 15 January; Canara keeps SMS for debits above ₹200 and credits above ₹500), while email alerts stay required for a customer with a registered address. The RBI text itself was not read. Sources: https://www.business-standard.com/finance/news/banks-stop-sms-alerts-transactions-500-or-less-january-2027-rbi-notice-126120900222_1.html, https://www.outlookmoney.com/banking/bank-sms-alerts-to-change-from-january-2027-what-customers-need-to-know

This replaces "do not add senders" in section 3. Exact addresses found:

| Bank | Sender | Grade | Source |
|---|---|---|---|
| Bank of Maharashtra | `mahaalert@mahabank.co.in` | confirmed (real mail in a public repo) | https://github.com/parkky21/panda |
| HSBC India | `hsbc@hsbc.bank.in` | confirmed (real card alert) | https://github.com/bhatvikrant/unmoney/pull/50 |
| HSBC India | `hsbc@mail.hsbc.co.in`, `alerts@mail.hsbc.co.in` | likely | https://github.com/Yolo-cell-hash/budgetify-email-engine |
| DCB | `alerts@dcbbank.com` | likely (author says real, no header seen) | https://github.com/johnyrahul/income-expense-tracker |
| DBS India | `digibankalerts@dbs.com`, `digibankconnect@dbs.com` | likely | https://github.com/dasAbhijit/jhapi |
| OneCard | `no-reply@getonecard.app` | likely | https://github.com/nklmthr/mypersonalfinance |
| Equitas | `esfb-alerts@equitasbank.com` | likely | https://github.com/KushuCon/vibemoney |
| Paytm | `no-reply@paytm.com` | likely | https://github.com/VectorOmega99/daylog |

Every other bank has only domains: seen on the bank's own pages, or with live mail records (MX) in DNS on 2026-12-23. No alert mail from them was seen, so a real inbox must still confirm them. Citi India has none: its consumer cards moved to Axis in 2024.

Paytm Payments Bank and MobiKwik have no senders. They are payment companies, and their mail reports payments made from other banks, so reading it could count one payment twice.

The senders added on 2026-12-23 are `strict` (#226): an email no template reads counts by itself only when it names the account and a reference or the transaction date.
