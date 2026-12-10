# Fincy — iOS Ingestion

How bank SMS reach Fincy on iPhone, what iOS allows, and what it does not. Resolves the feasibility check in ARCHITECTURE.md §13 #16 (`DECISIONS.md` #31).

> **Checked on:** 2026-12-05, against community guides and shipping apps (see Sources). Apple does not document this flow as a whole. Re-check on each major iOS release (September).

## 1. Verdict

**Feasible.** iOS has no SMS-reading API, but a Shortcuts **"Message" personal automation** can pass each incoming SMS to an **App Intent** that Fincy publishes. Several shipping expense trackers use this route (Pockito, EXPENDR, Fundstash, MoneyNotes+, Masareef).

**One-tap setup is not possible.** Apple's rules set the floor:

| iOS version | Setup | User steps |
|---|---|---|
| iOS 27 and later | Fincy ships a ready-made shortcut that includes the Message automation. Shortcuts adds the automation **switched off** ("That's Apple's rule"), so the user must turn it on. | 1. Tap "Add to Shortcuts" in Fincy, then "Add Shortcut". 2. Tap "Open Automation" and switch the automation on. 3. Tap "Allow" the first time it runs. |
| iOS 17 to 26 | A shared shortcut cannot bring its automation with it. The user builds the automation by hand, guided by Fincy (screens plus a short video). | About 5 steps: Automation, +, Message; set "Message Contains"; choose Run Immediately; add Fincy's action with input "Content"; turn off Show When Run. |

No app can create or enable a personal automation programmatically. Fincy supports both paths, iOS 17 and later (`DECISIONS.md` #34).

## 2. How it works

```
Bank SMS arrives
 → Shortcuts "Message" automation (Message Contains <keyword>, Run Immediately)
 → Fincy App Intent "Add Bank Message" (input: message Content), runs in the background
 → Swift gate: drop credential (OTP) shapes; keep only currency-bearing text
 → append to an encrypted on-device queue (Android has no such queue: it reads the SMS inbox, ARCHITECTURE.md §4)
 → next time Fincy is in the foreground: Dart drains the queue through the same engine
```

- **The same engine.** The App Intent does not parse. It gates, queues and returns. Parsing, reconciliation and categorisation happen in `packages/fincy_engine`, exactly as on Android (ARCHITECTURE.md §6).
- **Processing waits for the app.** iOS cannot run the Flutter engine headless from the intent the way Android's WorkManager drain does. Messages queue up and are processed on the next app open. ponytail: queue-then-drain; a background refresh task could drain earlier if users need it.
- **The intent lives in the main app target** and returns **nothing**. An intent that returns a value makes iOS ask "Allow … to output …?", which a locked phone cannot answer, so the message is lost.
- **Background mode.** `openAppWhenRun = false` (before iOS 26); `supportedModes` with `.background` on iOS 26 and later.

## 3. Constraints

- **No sender filter.** The Message trigger can only filter by senders saved in Contacts, and Indian banks send from alphanumeric IDs (e.g. `AD-HDFCBK`) that cannot be saved. The trigger filters by **text** instead.
- **Keywords.** Indian bank SMS write the currency as `Rs`, `Rs.`, `INR` or `₹`. Each keyword needs its own automation on iOS 17-26 (one shortcut can hold several triggers on iOS 27). The exact keyword set is a design task: wide enough to catch every bank, without OTP-only words.
- **Fincy will receive some personal messages.** A keyword like `Rs` also appears in personal texts and OTP messages. The Swift gate must apply the same body rules as Android's `IngestGate` (credential shapes, currency token) before anything touches disk, and the engine drops non-financial messages without a row (`DECISIONS.md` #10). The prominent disclosure must say this.
- **No history.** iOS cannot read past SMS. An iPhone user's ledger starts on the day they set up the automation. Bank statement import fills in history (`DECISIONS.md` #31).
- **Filtered senders.** With Messages' "Screen Unknown Senders" / "Filter Unknown Senders" on, bank messages from business names are screened and **the automation does not run** (reported by EXPENDR). Setup must check this and tell the user to turn it off. Whether India's Transactions/Promotions SMS filter has the same effect is unconfirmed; test on a device before release.
- **Locked phone and restarts.** The shortcut needs "Allow Running When Locked". Before the first unlock after a restart, protected files are unavailable; the queue file must use a data protection class that allows writes after first unlock, and messages that arrive before first unlock may be lost.
- **A banner per run.** iOS shows a notification each time a background automation runs. Users can hide it via Screen Time (Settings, Screen Time, Notifications, Shortcuts). The setup guide should say so.
- **Fragile setup.** Users can switch the automation off or delete the shortcut, and a shortcut update can create a duplicate ("… 1"). Fincy must notice silence (no messages for several days) and ask the user to check the automation.
- **Bank-app notifications.** From iOS 27, a Shortcuts **Notification** trigger can pass bank and UPI app notifications to the same intent (capped at 30 apps per trigger). This is iOS's counterpart to Android's notification listener, for a later phase.

## 4. Rejected alternatives

- **Message Filter extension** (`ILMessageFilterExtension`): only sees unknown senders and can only defer to a fixed server URL. Sending raw SMS to a server breaks `DECISIONS.md` #6.
- **A manually run "sync messages" shortcut** (SpendSense Pro): not automatic, against principle 1.

## 5. App Store

Apps that use this route are live on the App Store, including in India (SpendSense Pro, MoneyNotes+). No App Store rule against it was found. An App Store review check (the iOS counterpart of `GOOGLE_PLAY_COMPLIANCE.md`) is still to be written.

## Sources

Read on 2026-12-05:

- [Pockito: auto-track on iPhone with Shortcuts](https://pockitoai.app/guide/add-money/auto-track-iphone/) (iOS 27 ready-made automation that arrives switched off; iOS 17-26 manual steps)
- [EXPENDR: bank SMS expense tracker](https://expendrapp.com/bank-sms-expense-tracker-uae.html) (sender filter limited to Contacts; Screen Unknown Senders blocks the automation; first-run Allow)
- [Reading bank notifications to log expenses on Android and iOS (Masareef)](https://dev.to/mohamedgado/reading-bank-notifications-to-log-expenses-automatically-on-android-and-ios-3k7o) (App Intent spool design; no-output intent; iOS 27 Notification trigger)
- [Fundstash](https://fundstash.app/) (banner per background run)
- [SpendSense Pro](https://spendsensepro.com/) and [MoneyNotes+ on the App Store](https://apps.apple.com/app/moneynotes/id6758619999)
- [Apple: Shortcuts personal automations](https://support.apple.com/guide/shortcuts/apd690170742/ios) (automations are per device; not synced)
- [Apple Developer Forums: SMS automation for bank messages](https://developer.apple.com/forums/thread/705659)
