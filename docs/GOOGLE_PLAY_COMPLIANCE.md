# Fincy — Google Play Compliance

How Fincy qualifies for Google Play's restricted SMS permissions, and what the app, backend and store listing must do to keep that approval. This is the release gate referenced in ARCHITECTURE.md §4.

> **Policy checked on:** 2026-12-05, against the live Google Play Help Center pages listed under Sources. Google changes these policies several times a year. Re-check them before every Permissions Declaration submission and every release that changes how SMS data is used, and update this date.
>
> This document is an engineering reading of Play policy, not legal advice. Indian law (DPDP Act 2023) is a separate question; see `STATUS.md`.

## 1. The route Fincy uses

The SMS permission group is restricted. By default, only an app that is the user's **default SMS, Phone or Assistant handler** may declare it. Fincy is not, and will not become, a default SMS app.

Google Play "may provide a temporary exception to apps that aren't Default SMS, Phone, or Assistant handlers" when the permission enables a listed core functionality and "there's currently no alternative method to provide the core functionality". The exception table includes:

| Exception | Example (Google's wording) | Eligible permissions |
|---|---|---|
| **SMS-based money management** | "apps that track and manage budget" | `READ_SMS`, `RECEIVE_MMS`, `RECEIVE_SMS`, `RECEIVE_WAP_PUSH` |
| SMS-based financial transactions | "Unified Payments Interface (UPI), verifications for financial transactions" | the above plus `SEND_SMS` |

Every exception is "Subject to Google Play review and approval".

**Fincy applies under "SMS-based money management"** and requests `READ_SMS` (inbox scan, and live reading while the app is open through a `ContentObserver`, #134) together with `RECEIVE_SMS` (since 2026-12-10, #143, #144). `RECEIVE_SMS` only wakes a background read for payment notifications, and only while the user has payment alerts on. It does not request `RECEIVE_MMS`, `RECEIVE_WAP_PUSH`, `SEND_SMS` or `WRITE_SMS`. Requesting a permission the core feature does not need weakens the declaration.

Fincy does not qualify under "SMS-based financial transactions": it does not make payments (`DECISIONS.md` #18, #22).

### What "temporary exception" means for us

The exception can be narrowed or withdrawn by a later policy update. Fincy must keep working, in a reduced form, without SMS access:

- Notification-based ingestion (separately consented) still works.
- Account Aggregator is the long-term source that needs no SMS permission (ARCHITECTURE.md §12).
- The user can add or correct transactions by hand, which Play also expects as an alternative for anyone who declines a non-critical permission.

## 2. Requirements and how Fincy meets them

### 2.1 Core functionality

- **Policy:** only use SMS permissions "to enable your app's critical core functionality". Core functionality is "the main purpose of your app … Without which, the app is broken or rendered unusable". The app's description must "prominently document and promote its core feature(s)".
- **Fincy:** automatic expense tracking from bank SMS is the main purpose (PROJECT_OVERVIEW.md, principle 1). The Play listing's short and full description must lead with it, for example: "Tracks your spending automatically from bank transaction SMS."
- **Risk:** splitting, the UPI registry and investment tracking must read as features built on top of SMS-based tracking, not as the app's main purpose. A listing that leads with "Splitwise alternative" weakens the money-management case.

### 2.2 Permissions Declaration Form

- Declare `READ_SMS` and `RECEIVE_SMS` in Play Console (Policy > App content > Sensitive permissions). An app that lacks the form "may be removed from Google Play".
- The form needs a **video demonstration** (a YouTube link is preferred). The video shows: the app opening on a real device, the flow to the prominent disclosure (whole text visible), the permission prompt, and the core feature working (a bank SMS arriving and turning into a categorised transaction). Use synthetic SMS sent to a test device, never real personal messages.
- Submitting starts an **extended review that can take several weeks**. Plan the first submission well before any launch date, on an internal or closed testing track.
- **Re-submit** the form whenever the way Fincy uses SMS changes ("If you change the way your app uses these restricted permissions, you must submit the Permissions Declaration Form again").
- A build that is not approved must not ship `READ_SMS` / `RECEIVE_SMS` in its manifest. Apps "may not declare use of the above permissions in the manifest. This includes placeholder text in the manifest."

### 2.3 Prominent disclosure and consent

Required by the User Data policy, and checked in the declaration video.

- An **in-app disclosure screen** comes immediately before the Android SMS permission prompt. It is not enough to put this in the privacy policy or the store listing.
- Payment alerts add one sentence to the same SMS disclosure page (`disclosureAlerts`, `mobile/lib/l10n/app_en.arb`): "While payment alerts are on, Fincy reads new bank SMS in the background to notify you, and the messages never leave your phone." The Settings "Payment alerts" switch shows a Continue / Not now dialog with that sentence before it asks for `RECEIVE_SMS`; The dialog appears when `READ_SMS` is granted and `RECEIVE_SMS` is not (the switch asks `RECEIVE_SMS` alone through `requestReceiveSms`), and once at app open for an existing install with alerts on (stored flag `receive_sms_asked`). Not now still turns alerts on, and the SMS permission prompt is skipped.
- It says, in plain language: Fincy reads bank and payment SMS on this device to track spending; it ignores personal messages and OTPs; message text never leaves the phone; what does leave the phone (transaction data for sync and backup, and only if the user opts in, a category for a UPI ID).
- Consent is a **distinct affirmative action** (a button such as "Allow SMS access"). Tapping away, back, home, or a timeout is not consent.
- Notification access has its own disclosure and consent (ARCHITECTURE.md §4).
- Payment alerts (#143) read bank SMS in the background. The SMS disclosure and the alerts switch copy must say so before `RECEIVE_SMS` is requested. Re-check the wording and re-submit the declaration form with the new use (section 2.2). Open item, owner.
- The user can decline and still use the app with manual entry. "Users may not be manipulated or forced into consenting to any non-critical permission."
- Revoking access in settings stops collection (components disabled; ARCHITECTURE.md §4, §10). Switching payment alerts off disables the SMS receiver and cancels any queued background read (`AlertsSwitch`).

### 2.4 Data use limits

Google's policy on SMS-derived data, and how Fincy's design maps to it:

| Policy (quoted) | Fincy |
|---|---|
| "Apps may only use the permission (and any data derived from the permission) to provide approved core app functionality" | Transaction data is used only for tracking, categorisation, analytics, splitting and sync inside Fincy. |
| Use "may not be extended for any other purpose (for example, improving other apps or services, advertising, or marketing purposes)" | No ads targeted on spending data. No marketing use. No feeding other products. |
| "may never be sold nor shared for a purpose facilitating sale"; invalid: "Any transfer that results in a sale of this data (including SDKs that sell this data)" | Never sell data, aggregated or not. Every SDK is checked for data resale before it is added. |
| Invalid: "Research (like market research based on SMS)" | No spending-trend reports or insights sold or given to third parties. |
| "personal loans or budgeting apps may not exfiltrate or share non-financial or personal SMS history of a user" | The native gate admits only alphanumeric senders with a currency token; non-financial messages are counted, never stored (`DECISIONS.md` #6, #10). |
| "Don't store or share unnecessary SMS or Call Log data." | No raw message text is stored or uploaded anywhere (`DECISIONS.md` #6). |
| "You may not use alternative methods (including other permissions, APIs, or third-party sources) to derive data attributed to Call Log or SMS related permissions." | The notification listener reads only an allowlist of bank and UPI app packages. It must never include SMS apps (Google Messages, OEM messaging apps), or it would read SMS through a side door. |

**UPI ID category registry.** The registry shares data derived from SMS (a keyed identifier for a UPI ID and a category) across users. Fincy's position is that this serves a core feature inside the app (categorisation), which the policy allows. Keep it that way:

- opt-in, with its own disclosure;
- only general categories (never health or investments, #213), shown only once at least 5 distinct users agree (`DECISIONS.md` #20, #24);
- no amounts, times or payer identities;
- never used outside Fincy, never sold, never offered as a dataset or API to anyone else.

Describe it explicitly in the declaration and the privacy policy. A reviewer who finds an undisclosed cross-user data flow can reject the app.

**Bank request.** "Request my bank" sends only the bank name the user typed (`POST /v1/bank-requests`, 2-80 characters, with the account id, deleted with the account). It carries no SMS text, sender code, amount or other SMS-derived data, so it is user-provided input, not data derived from the SMS permission. "Senders we can't read yet" is counted on the phone from sender codes and never sent. Outside the sample below, keep it that way: never attach an unread sender or message to a request.

**Bank request sample (#231, off).** Behind the `FINCY_BANK_SAMPLE` build flag, off by default; with it off the request is as above. With it on, the user pastes one bank message into a field, sees exactly what will be sent and ticks to include it. The phone masks it first; the server refuses unmasked values, keeps it at most 180 days and deletes it with the account (`SECURITY.md` §9). No sender code is sent. The pasted text is user-provided, but it is normally a copy of a bank SMS, so treat the masked text as SMS-derived data leaving the phone. **Before the flag is turned on:** (1) a line in the privacy policy saying what is sent, why, and for how long; (2) the Data safety form updated to declare it (optional, user-initiated); (3) the owner's OK. Also re-check the in-app disclosure and the Permissions Declaration wording, which say message text stays on the phone.

**Original SMS view (#102).** "View original SMS" reads one message from the inbox when the user taps it, using the held `READ_SMS` permission, and shows it on the phone only. The text is not stored, uploaded or shared; merchant logos are bundled assets, never fetched.

### 2.5 Privacy policy

A public privacy policy URL is required in Play Console and must be linked inside the app. It describes what Fincy reads, what it stores on the device, what it sends to the backend, the UPI registry, retention, deletion and export, and a contact address. It must match the prominent disclosure and the Data safety form.

### 2.6 Data safety form

Play Console > App content > Data safety. Declare, consistently with the privacy policy:

- **Financial info** (transaction details), collected; transferred to the backend for sync and backup; encrypted in transit; the user can request deletion.
- **Messages:** SMS are read and processed on the device. Raw message text is not collected (not transmitted off the device). Re-check Google's definition of "collected" when filling this in.
- **Gmail (optional, `DECISIONS.md` #103):** bank and card alert emails are read and processed on the device with the user's consent (`gmail.readonly`). Raw email text is not collected (not transmitted off the device). The transaction details derived from it are Financial info, stored on the phone only (encrypted ledger) and never synced to the backend (`DECISIONS.md` #110), so no Gmail-derived data reaches a server. The linked address and the last-sync time are stored on the phone only. Re-check Google's definition of "collected" when filling this in. Google's API Services User Data Policy applies: the Limited Use statement is in `site/privacy.html`, and the restricted-scope verification is an owner action (`GMAIL_SETUP.md`).
- The UPI registry contribution, as optional.
- **Scan to pay (section 3.2):** no photos or video are collected or transmitted. The camera frame is read on the device and discarded. The scanned payee, UPI ID and category are stored on the phone only (the encrypted ledger). The ML Kit SDK inside `mobile_scanner` does collect diagnostics, so declare, as collected by the SDK, used for analytics and app functionality only, not shared for advertising: **Device or other IDs** (per-installation identifiers), **App info and performance > Diagnostics**, and device information as Google's ML Kit disclosure lists it. Re-read `https://developers.google.com/ml-kit/android-data-disclosure` when filling the form.
- Phone numbers: a number the user picks is sent once for the Fincy lookup and not stored; numbers of non-users are never stored on the server (section 3.3, `DECISIONS.md` #177).
- **Splits with Fincy users:** the title, amounts, category, notes and settle-ups are stored on the backend and shown to the people in the split. Declare them as Financial info and Other user-generated content, collected, app functionality. The in-app texts (`privacyBody`, `helpFaq2A`, `termsBody`) say so.
- Photos and the FCM token (section 3.3).
- **Statement PDFs (section 3.4):** a statement the user picks is read on the device and not collected. The file, its text and its password are not stored or sent. The payments added from it are Financial info, stored on the phone only.

### 2.7 Financial features declaration

Every app on Play must complete Play Console > App content > Financial features, even apps with no financial features. Fincy offers no loans, so the India RBI digital-lending rules do not apply. Which category to select is an owner decision (see `STATUS.md`). If Fincy ever adds lending, credit scores or loan offers, the RBI and Play lending rules apply in full.

## 3. Other permissions and APIs

| Need | Approach | Play status |
|---|---|---|
| Read payment app notifications | `NotificationListenerService`, user-granted in system settings, allowlisted packages only | No Play declaration form found (2026-12-05). The User Data policy (disclosure and consent) applies. Android 15+ hides OTP notifications from ordinary listeners, which suits Fincy since it never wants OTPs. |
| Open UPI apps (`DECISIONS.md` #22; settle-up no longer uses it since #93, kept for Scan to pay if it is turned on again) | `<queries>` element with a `upi://pay` intent signature | Do **not** use `QUERY_ALL_PACKAGES`. It is a high-risk permission that needs its own declaration, and Play requires the narrower `<queries>` route when it works. |
| Popups over other apps | `SYSTEM_ALERT_WINDOW` | Deferred (`DECISIONS.md` #23). The payment popup does not use it: `PopupActivity` is an ordinary translucent Activity, started from a notification action tap (`exported="false"`, no overlay permission). |
| Background drain | WorkManager | No special permission. Avoid foreground services unless needed; foreground service types have their own Play declarations. |
| Accessibility services | Not used | Never use them to read other apps' screens. That is a policy violation (REVIEW_CHECKLIST.md). |

### 3.0 Payment app notifications (built 2026-12-08, `DECISIONS.md` #104)

- **Service and permission:** `FincyNotificationListener` (`<service>` with `android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE"`, `exported="true"` as the system requires, one `NotificationListenerService` intent filter). There is no manifest permission to request: the user switches Fincy on in Android's Notification access screen. No Play declaration form exists for it; the User Data policy (prominent disclosure and consent) applies.
- **Gmail wake (#159):** the listener also watches one more package, Gmail (`com.google.android.gm`), as a wake-only signal. It uses only the fact that Gmail posted a notification, to start a background Gmail check; it never reads the notification's title, text or extras. Gmail is not an SMS app. Disclosed (2026-12-10) in the shared notification-access copy (onboarding and Settings, `notifAccessGmail`) and in `site/privacy.html`.
- **Gmail restricted scope in the background (#159):** with alerts on and Gmail linked, `gmail.readonly` is also used in the background (silent token, never a prompt, incremental, on-device only). The Limited Use statement and the restricted-scope verification (`GMAIL_SETUP.md`) must cover background access; no Gmail data leaves the phone.
- **Disclosure:** the onboarding step `notifAccess` (Android only, after the banks step) says what is read (notifications from payment, bank and shopping apps such as Google Pay, PhonePe, Paytm and Amazon), what is not (every other app, chats, OTPs; SMS is not read this way) and that the text never leaves the phone. "Allow notification access" only opens the system screen; "Not now" continues. Settings > Your data > "Read payment notifications" shows the state and reopens the screen, where the user can switch it off.
- **In-app entries (#160, 2026-12-11):** the Home notice, the Payment alerts subtitle and the Settings "Open Notification access" button (while access is off) open a dialog with the same disclosure copy as onboarding (`NotificationAccessCopy`: what is read, what is not, that text stays on the phone) and "Allow notification access" / "Not now" before the system screen. While access is already on, the button opens the system screen at once so the user can switch it off.
- **Allowlist:** 78 payment and bank app packages (names checked against Play on 2026-12-23; `com.snapwork.hdfc` is off Play and kept for phones that still have it), identical to `notificationApps` in `mobile/assets/parser/bundle.json` (a Gradle test fails if they differ). It never contains an SMS or messaging app. A notification from any other package is dropped before its extras are read. Re-verify package names against Play before each release (`REVIEW_CHECKLIST.md`).
- **Gate and queue:** the same `IngestGate` rules as SMS (a rupee amount, not an OTP). What passes goes to an app-private queue in `noBackupFilesDir` holding only package, title, text, time and key; capped at 500 (oldest dropped); an entry is deleted once the app drains it. The app drains on open and resume and the text goes straight into `RawText`; it is never logged, sent or stored in the ledger.
- **Data safety form:** notification text is processed on the device and not collected (not transmitted off the device), the same position as SMS (section 2.6).

### 3.0a Payment alerts: `RECEIVE_SMS` and notifications (built 2026-12-10, `DECISIONS.md` #143, #144; on `feat/payment-notifications`)

- **Receiver:** `SmsReceiver` is declared `enabled="false"` and `android:permission="android.permission.BROADCAST_SMS"`, so only the system can send to it. It is enabled only while payment alerts are on.
- **Gated in memory, nothing stored:** it reads the sender and body only to run `IngestGate` (alphanumeric sender, rupee amount, no OTP shape). An admitted message only kicks a background read; the text is then dropped. It is not stored, logged, queued (`PendingQueue` is dropped) or put in WorkManager input. The read itself goes through the SMS inbox with `READ_SMS`, like any other read. The text never leaves the phone.
- **Notification privacy:** the notification text can show on a lock screen. Each notification is `VISIBILITY_PRIVATE` with a public version that says only "New payment" (no amount, no payee), so the lock screen shows nothing sensitive; the full text shows when the device is unlocked. When the user hides amounts, the text itself shows "₹ ••••" (the same masking as Home). Notifications are a local display of ledger data on the phone, not a transmission. `SECURITY.md` §8.
- **Merged manifest from our config (2026-12-10):** `READ_SMS`, `RECEIVE_SMS`, `POST_NOTIFICATIONS`, `USE_BIOMETRIC` (and `CAMERA` and the camera feature removed). New components: `SmsReceiver` (not exported to apps: the permission guards it), `PopupActivity` (`exported="false"`), `AlertAcceptReceiver` (`exported="false"`, the Yes button of a payment notification, #162: only its own immutable PendingIntent reaches it), WorkManager's own components (`work-runtime`), `FincyApplication`. Re-read the release merged manifest before submission (section 4).

### 3.1 Sign-in SDKs and permissions (milestone 2, added 2026-12-06)

| SDK | Use | Data it sees | Permissions it adds |
|---|---|---|---|
| Firebase Auth (`firebase_auth`) | Phone OTP, and the credential for Google and Apple sign-in | Phone number, name and email from the provider, the ID token | None |
| Google Sign-In (`google_sign_in`) | Google sign-in | Google account id, name, email, ID token | None |
| Sign in with Apple (`sign_in_with_apple`, iPhone only) | Apple sign-in | Apple user id, name, email, identity token | None |
| Truecaller (`truecaller_sdk`, `OPTION_VERIFY_ONLY_TC_USERS`) | One-tap sign-in for Truecaller users | Phone number and name, through an authorization code the backend exchanges (`DECISIONS.md` #64) | None. The optional `READ_PHONE_STATE`, `READ_CALL_LOG` and `CALL_PHONE` apply only to `OPTION_VERIFY_ALL_USERS`, which Fincy does not use and does not declare |
| `local_auth` | Optional app lock (biometric, device PIN fallback) | Nothing leaves the device | `USE_BIOMETRIC` |
| `sms_autofill` | The SIM phone-number hint only | The user picks a number in the system sheet | None. It is not used to read SMS, so no `READ_SMS` or `RECEIVE_SMS` is added for OTP: Firebase reads its own code through the system SMS Retriever |
| `permission_handler` | The notifications prompt only | None | `POST_NOTIFICATIONS` (Android 13+) |
| Scan to pay (own code, decision #89; switched off 2026-12-08, #92 and #94) | Off: nothing runs. If turned on again, the camera reads a UPI QR on screen; images are never stored or sent | None | None while off (`CAMERA` is stripped from the manifest). If turned on again: `CAMERA`, with `uses-feature camera required=false` (section 3.2) |
| `mobile_scanner` (bundled Google ML Kit barcode model; linked but never run while Scan to pay is off) | Reads the QR on the phone | No image, no scanned text. The SDK sends diagnostics to Google over HTTPS: device information, application information, per-installation identifiers, performance metrics, API configuration, error codes | `CAMERA` (above) |
| `flutter_svg` | Draws the bundled merchant logo SVGs on the transaction tile | Renders local asset files only; no network, no permission | None |
| `image_picker` (Android system photo picker) | Gallery route: one picture the user picks | Only that file, read on the phone and deleted after; nothing is sent | None |

**Merged manifest (read 2026-12-06, milestone 2 build; `RECEIVE_SMS` and WorkManager were added 2026-12-10, section 3.0a):** `ACCESS_NETWORK_STATE`, `INTERNET`, `POST_NOTIFICATIONS`, `READ_SMS` (milestone 1), `USE_BIOMETRIC`, `USE_FINGERPRINT`, `com.android.vending.BILLING`, `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (AndroidX), `READ_GSERVICES` (Google Play services) and `com.truecaller...read_account_state` (Truecaller SDK). `RECEIVE_SMS` is declared since 2026-12-10 (section 3.0a); there is no phone, call-log or contacts permission. `permission_handler_android` is pinned to 13.0.1 (see `COMMON_FOOTSHOTS.md`). The paywall lists only features that are built (history, trends, per-category budgets, recurring, unlimited splits), so the store listing must not claim more.

None of these SDKs receives SMS-derived data. Before the first release: add the sign-in data (phone number, name, email, ID tokens, device id) to the privacy policy and the Data safety form (collected; used for account management; encrypted in transit), and re-check the Truecaller and Firebase terms (#64).

### 3.2 Scan to pay: camera (added 2026-12-08, `DECISIONS.md` #89; switched off, #92 and #94)

**Status (2026-12-08):** Scan to pay is switched off. The release manifest has no `CAMERA` permission (stripped with `tools:node="remove"`), no camera `uses-feature`, no widget, tile or shortcut, and the app never asks for the camera. The ML Kit barcode code stays linked through `mobile_scanner`, but ML Kit's start-up provider (`MlKitInitProvider`, which would otherwise run at every app launch) is also stripped with `tools:node="remove"`, so no ML Kit code runs while the switch is off. Note for the Data safety form: with no ML Kit code running, it should send no diagnostics; confirm on a release build before filling the form, and treat the rest of this section as the plan for turning the feature on again.

- **Permission:** `CAMERA`, with `<uses-feature android:name="android.hardware.camera" android:required="false"/>` so Play does not hide Fincy from devices without a camera. Camera is not a restricted permission and needs no declaration form, but the User Data policy applies.
- **Purpose:** the camera reads a UPI QR code on screen so Fincy can open the user's UPI app and remember who was paid. Nothing else uses it.
- **In-context request:** the permission is asked the first time the scanner opens (from Home, the home-screen widget, the Quick Settings tile or the shortcut), never at install, onboarding or app start. If the user declines, the screen explains and offers the gallery route; the rest of the app is unaffected.
- **Images:** the live frame is analysed on the phone by `mobile_scanner` with its bundled on-device ML Kit model (no model download). No image is logged or sent anywhere, and the live frame is never saved. Google's ML Kit barcode scanning, bundled in `mobile_scanner`, reports SDK diagnostics to Google over HTTPS (per Google's ML Kit data disclosure: device information, application information, per-installation identifiers, performance metrics, API configuration, error codes). This is the only network use of the scanner.
- **Gallery:** "Pick from photos" uses `image_picker` with the Android system photo picker (`useAndroidPhotoPicker`). The user picks one image and Fincy gets only that file: it is read on the phone, deleted right after, and nothing is sent. No storage, media or photo permission is declared (no `READ_MEDIA_IMAGES`, no `READ_EXTERNAL_STORAGE`).
- **Stored data:** the scanned payee name, UPI ID, merchant category code and a timestamp go into the encrypted on-phone ledger (`scan_intents`). Matched scans are kept; a payment matches a scan by its own time (from 60 seconds before to 30 minutes after the scan), however late its SMS is read; unmatched ones are deleted after 90 days. Account delete and sign-out wipe them with the ledger. Nothing is uploaded.
- **Payments:** Fincy does not process payments and does not hold money. It hands the original `upi://` URI to the user's UPI app through the standard Android intent (a chooser when there is no default). This is not the "SMS-based financial transactions" exception (section 1); Fincy still does not apply under it. Only `upi://` URIs are handed over (`SECURITY.md` section 8).
- **Entry points:** a home-screen widget, a Quick Settings tile and a static shortcut open the scan screen. None declares a permission beyond `CAMERA`.
- **iOS:** `NSCameraUsageDescription` states the same purpose. The App Intent opens the app to the scan screen.

### 3.3 Splits full: contacts, photos, camera and push (added 2026-12-12, `DECISIONS.md` #177-#179)

- **Contacts:** "Pick from contacts" uses the system contact picker (`flutter_native_contact_picker`, out of process). The user picks one contact and Fincy gets only that name and number. No `READ_CONTACTS` is declared and the app never reads the address book. The number goes once to `POST /v1/people/lookup` to see whether the person is on Fincy; the server stores and logs nothing. The number of a person who is not on Fincy stays on the phone. A prominent disclosure is probably not required for one user-picked contact, but the add-person sheet shows a one-line note: "Fincy checks the number you pick to see if they're on Fincy. Numbers of people not on Fincy stay on your phone." No select-all and no bulk upload. Re-check this reading of the policy before release.
- **Photos:** group and split photos (receipts, bills) come from `image_picker`'s Android Photo Picker (no `READ_MEDIA_*`, no `READ_EXTERNAL_STORAGE`), are resized on the phone and uploaded to Fincy's private storage (AWS Mumbai, encrypted at rest, served only to the people in the group or split).
- **Camera:** a photo is taken through `image_picker`'s system camera intent, so Fincy needs no `CAMERA` permission. Keep `CAMERA` stripped (`tools:node="remove"`, section 3.2) and check the merged manifest.
- **Push:** `firebase_messaging` registers an FCM token (a device or other ID) for split and invite notifications; the user can switch them off in Settings. Android 13+ uses the existing `POST_NOTIFICATIONS` prompt; channel "Splits".
- **Invite messages:** "Invite to Fincy" opens SMS, WhatsApp or the share sheet with a message the user sees and sends (the inviter's name and a download link). Fincy sends nothing to the invited person.
- **Data safety additions:**
  - **Phone number** (another person's, picked by the user): collected, ephemeral (used for the lookup, not stored), app functionality, encrypted in transit, not shared.
  - **Photos:** collected, app functionality, encrypted in transit; the user can delete them (delete the split, the group or the account).
  - **Device or other IDs:** the FCM token, app functionality.
- **iOS App Store:** `CNContactPickerViewController` needs no contacts permission and no `NSContactsUsageDescription`. Guideline 5.1.2(iv) (no contact database, no select-all) is met. 5.1.2(v) is met by a user-started invite with the message shown before it is sent (share sheet or prefilled SMS). Keys: `NSPhotoLibraryUsageDescription` (new), `NSCameraUsageDescription` (text updated for receipts and group photos), the Push Notifications capability and the `remote-notification` background mode. Privacy labels: Photos, Device ID, Phone Number (not stored). Check that the Firebase Messaging version ships its privacy manifest.
- **DPDP:** the Rules were notified on 2025-11-13; notice, consent and safeguard duties apply from 2027-05-13. A non-user's number is personal data. Fincy sends it nowhere except the transient lookup and stores nothing about that person. Counsel to confirm the lookup and the invite message (`STATUS.md`, Waiting on owner).

### 3.4 Bank statement import (added 2026-12-13, `DECISIONS.md` #194, #195)

- **File picking without storage permission:** `file_selector` opens the system file picker (Android Storage Access Framework, iOS document picker) on PDFs. Fincy gets only the file the user chooses. No `READ_EXTERNAL_STORAGE`, `READ_MEDIA_*` or `MANAGE_EXTERNAL_STORAGE`, and none may be added. Check the merged manifest.
- **On-device reading:** `pdfrx` (PDFium, bundled; no network) takes the text of each page on the phone. The picker's cache copy is deleted once read, and the PDF is never copied into app storage.
- **Password:** a locked PDF asks for its password in a dialog. It goes to PDFium and nowhere else: not stored, not logged, not sent.
- **No text kept:** the extracted text lives in memory while the page is open. Logs carry counts only.
- **Data safety:** files the user chooses are read on the device and not collected or shared. The payments added from a statement stay on the phone and are never synced (same as Gmail, `DECISIONS.md` #110).

## 4. Submission checklist

Before the first submission, and again before any release that changes how SMS data is used:

- [ ] Policy pages re-checked; the "Policy checked on" date above updated.
- [ ] Manifest declares only `READ_SMS` and `RECEIVE_SMS` from the SMS group.
- [ ] Prominent disclosure screen comes before the permission prompt, with an affirmative button; declining still leaves a usable app.
- [ ] Store listing leads with SMS-based expense tracking.
- [ ] Privacy policy published, linked in Play Console and in the app, and matching the disclosure.
- [ ] Data safety form matches the privacy policy and the actual network traffic.
- [ ] Financial features declaration completed.
- [ ] Permissions Declaration Form completed for `READ_SMS` and `RECEIVE_SMS`, with a demo video using synthetic SMS only.
- [ ] Sign-in SDKs (section 3.1) listed in the privacy policy and the Data safety form; merged manifest read once (`./gradlew :app:processReleaseManifest`) to confirm only `READ_SMS`, `RECEIVE_SMS`, `POST_NOTIFICATIONS` and `USE_BIOMETRIC` come from our config and the SDK permissions listed in section 3.1 and no unexpected phone or call-log permission is merged in.
- [ ] Every SDK in the build checked: no SMS-derived data reaches analytics, crash reporting or ads SDKs, and no SDK resells data.
- [ ] Notification listener allowlist contains no SMS apps.
- [ ] Scan to pay is switched off (#94): the merged release manifest has no `CAMERA`, no camera `uses-feature`, no `ScanWidgetProvider`, no `ScanTileService` and no `android.app.shortcuts`. Only if it is turned on again (section 3.2): `CAMERA` is requested only when the scanner first opens (never at onboarding); `uses-feature camera required=false`; no storage or media permission merged; Data safety and privacy policy say images never leave the phone; only `upi://` is handed over.
- [ ] Splits full (section 3.3): no `READ_CONTACTS`, `READ_MEDIA_*` or `CAMERA` in the merged manifest; the add-person note is shown; Data safety lists Phone number (ephemeral), Photos and Device or other IDs (FCM token); the privacy policy matches.
- [ ] No `QUERY_ALL_PACKAGES`; UPI apps found through `<queries>`.
- [ ] Submitted to an internal or closed testing track first, with weeks of slack before launch.

## 5. Open items

- **Payment alerts disclosure (2026-12-10):** the SMS disclosure page and the alerts-switch dialog now carry the background-reading sentence (section 2.3). Owner: re-check the wording and re-submit the declaration form (section 2.2) before release.
- **Financial features category** to declare (owner decision, `STATUS.md`).
- **Notification listener policy:** Google's "Permissions and APIs that Access Sensitive Information" page could not be read in full on 2026-12-05. Re-check it for notification-access rules before building the listener.
- **India-specific Play rules** for non-lending finance apps: none found on 2026-12-05. Re-check before launch.

## Sources

Read on 2026-12-05:

- [Use of SMS or Call Log permission groups](https://support.google.com/googleplay/android-developer/answer/10208820) (exception table, core functionality, declaration form, invalid uses)
- [Preview: Use of SMS or Call Log permission groups, July 2026 policy updates](https://support.google.com/googleplay/android-developer/answer/17225965) (the money-management row is unchanged; the only change removes phone-call account verification from `READ_CALL_LOG`, effective 2027-01-27)
- [Permissions and APIs that Access Sensitive Information](https://support.google.com/googleplay/android-developer/answer/16558241) (default-handler rule, data use limits, no derivation through other APIs)
- [Prominent Disclosure and Consent Requirement](https://support.google.com/googleplay/android-developer/answer/11150561)
- [User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311)
- [Permissions Declaration Form](https://support.google.com/googleplay/android-developer/answer/9214102) (video demo, extended review)
- [Financial features declaration](https://support.google.com/googleplay/android-developer/answer/13849271) and [Financial Services policy](https://support.google.com/googleplay/android-developer/answer/9876821)
- [QUERY_ALL_PACKAGES policy](https://support.google.com/googleplay/android-developer/answer/10158779) and [Declare package visibility needs](https://developer.android.com/training/package-visibility/declaring)
