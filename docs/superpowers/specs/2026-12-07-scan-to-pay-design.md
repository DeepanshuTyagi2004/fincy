Switched off by decisions #92 and #94 (2026-12-08); code kept for a later re-enable.

# Scan to pay (optional)

**Date:** 2026-12-07 · **Branch:** `feat/smart-ledger` · **Decision:** #89 (partly supersedes #18)

## Intent

SMS rarely tells Fincy who was paid or what kind of shop it was. Only 40 of the owner's 3,055 debit SMS carry the payee's UPI ID, and NPCI offers no category lookup for analytics.

A UPI QR code carries both. The fields are:

- `pa`: the UPI ID.
- `pn`: the payee name.
- `mc`: the merchant category code (MCC). A person-to-person QR has `0000` or no `mc`.

If the user scans through Fincy, Fincy learns these before handing the payment to the user's own UPI app. When the bank SMS arrives, Fincy already knows the category.

It must be optional and as fast as opening a UPI app's own scanner. Passive SMS tracking stays the default.

## Goals

1. Scan a UPI QR and open the user's UPI app with the payment filled in, with no Fincy screen in between.
2. Use the scan's UPI ID, name and MCC to categorise the matching SMS payment.
3. Make the scanner reachable in one gesture:
   - an app shortcut (long-press the icon),
   - a Quick Settings tile,
   - a home-screen widget with a scan button (#90 dropped the separate "Fincy Scan" launcher entry).
     - Samsung: Settings > Advanced features > Side button > Double press > Open app.
     - Nothing: double press power, which can open any app or app shortcut.
   - On iPhone: an App Intent for the Action button, Back Tap, Control Center and Siri.
4. A short in-app guide shows the user how to set the gesture on their phone.

## Non-goals and limits

- **No payment handling.** Fincy never makes, holds, routes or changes a payment, never sees the UPI PIN, and never reads the UPI app's screen.
- **No Pixel double-press.** Pixel's double-press power can only open the camera or the default wallet (Android 16). Fincy cannot bind it, and neither can other UPI apps. Pixel users get the tile and the shortcut.
- **Some payments may not complete.** Some UPI apps limit or decline person-to-person payments that arrive by intent from another app. Fincy cannot see this. If the hand-off fails to open an app, Fincy says so and offers "Open UPI app" (launch only).
- **No new money flows:** no collect requests, mandates, autopay or saved cards.

## Design

### Scanner

- Flutter `mobile_scanner` (CameraX and the bundled on-device ML Kit barcode model). The picture never leaves the phone; the ML Kit SDK reports diagnostics to Google (device and app information, per-install identifiers, performance metrics, error codes), which the privacy policy and Data safety form state.
- The camera starts at once. There is a torch toggle, and "Pick from gallery" for a QR screenshot.
- The CAMERA permission is asked the first time Scan is used, never at onboarding.
- The scan screen shows no financial data, so it opens without the app lock. Closing it, or returning from the UPI app, ends it. It never shows Home first.

### QR parsing (engine, pure)

- **UPI URI:** `upi://pay?pa=…&pn=…&mc=…&tr=…&am=…&cu=INR&tn=…`, also with the `UPI://` prefix and URL encoding.
- **Bharat QR (EMV):** read the UPI VPA from the merchant account template (tags 26-51 containing a `@` VPA), the MCC from tag 52 and the name from tag 59.
- **Validation:**
  - `pa` must be a valid UPI ID, and `mc` must be 4 digits.
  - Anything else gives "This isn't a UPI QR".
  - Unknown parameters are passed through untouched.

### Hand-off

- An Android `Intent.ACTION_VIEW` with the original `upi://pay?…` string, unchanged. It goes through a new Pigeon host method `openUpiPayment(String uri)`, which returns `opened` or `noUpiApp`.
- The system chooser lets the user pick or remember an app.
- iOS uses `UIApplication.open` of the same URI.
- For Bharat QR, Fincy builds a `upi://pay` URI from `pa`, `pn`, `mc` and `am` (and `tr` if present).

### Matching the payment

- Each scan stores a local `scan_intents` row: `pa`, `pn`, `mc`, `scannedAt`, `amountPaise?` (from `am` if the QR had one) and `matchedTxnId?`.
- It matches a debit transaction in the 30 minutes after the scan when either of these holds:
  - the transaction's UPI ID equals `pa`, or
  - its payee name matches `pn` (cleaned, equal or one a prefix of the other) and the amount equals `am` when `am` is known.
- On a match, classification uses the scan:
  - **Category:** from the MCC through a bundled `mcc.json` table. For example:
    - 5411 → groceries
    - 5812/5814 → food
    - 4121 → transport (taxis)
    - 5541/5542 → fuel
    - 4111 → transport
    - 5912/8062 → health
    - 4814/4900 → utilities
    - 5311/5651 → shopping
    - 7832 → entertainment
    - 4511 → travel
    - 6211 → investments

    `0000` or unknown → no category from the scan.
  - **Payee:** `pn` fills a missing counterparty, and `pa` fills a missing UPI ID.
- **Precedence:** the scan sits with the merchant directory, above patterns and keywords and below user decisions, user rules and transfers. Its reason reads "From your scan · {category}".
- A payment matches a scan by the payment's own time (60 seconds before to 30 minutes after the scan), however late its SMS is read; there is no clock-based expiry. Unmatched rows older than 90 days are deleted; matched ones stay.
- Recording a scan only stores it, so the hand-off to the UPI app is never slowed; the next import or classify does the matching.

### Entry points

- **Android:**
  - Home gets a "Scan to pay" action in the chooser card.
  - A static app shortcut is `fincy://scan`.
  - A `TileService` provides the Quick Settings tile.
  - A native `AppWidgetProvider` home-screen widget ("Scan to pay", teal, no periodic updates) starts `MainActivity` with the tile's scan marker through an immutable explicit `PendingIntent`.
  - Decision #90 (2026-12-08, partly supersedes #89): there is no separate "Fincy Scan" launcher alias or icon. The scanner is reached from inside Fincy, the widget, the tile and the long-press shortcut. Samsung (One UI 7+): Settings > Advanced features > Side button > Double press > Open app > Fincy > gear > Scan to pay uses the static shortcut; One UI 6 or older opens Fincy only.
  - Cold start goes straight to the scan route.
- **iOS:**
  - An `AppIntent` "Scan to pay" opens the app on the scan route.
  - An `AppShortcutsProvider` exposes it to Siri, the Action button, Back Tap (through Shortcuts) and Control Center (iOS 18 control).
- **Settings > Scan to pay** holds:
  - an on/off switch (on by default),
  - "Set up a quick gesture", a guide picked by phone make: Samsung, Nothing, Pixel (tile only) and others (tile and shortcut), and iPhone.

## Constraints

- **Google Play:** the CAMERA permission is used only for scanning, with an in-context explanation. Images never leave the phone. Update `GOOGLE_PLAY_COMPLIANCE.md` (permissions, Data safety) and the privacy draft.
- **Data:** scan rows stay on the phone and are erased with the ledger. They are not SMS data.
- **Tests:** coverage stays at 100%. Platform code gets unit tests: the Kotlin intent builder and tile, and a Swift App Intent left unbuilt (no Xcode here, as with #60).

## Left to the builder

- The exact Pigeon additions.
- The widget layout of the scan screen, within `UI_RULES.md`.
- The schema v5 details.
- Guide copy per phone make.
