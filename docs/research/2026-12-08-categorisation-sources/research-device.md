# Device-side UPI payee data: research (2026-12-08)

Labels: CONFIRMED = primary/official page I fetched. REPORTED = secondary. UNVERIFIED = searched, no source found; do not rely on it.
Search tool was weak. Several asked items have NO sourced answer. Those are flagged, not guessed.

## 1. UPI app notifications / NotificationListenerService
- Exact text of GPay/PhonePe/Paytm/slice/CRED/BHIM/Amazon Pay "paid" notifications: UNVERIFIED. No source found for payee name/VPA/amount/reference per app. Must be captured from real devices.
- REPORTED: an F-Droid UPI tracker dropped notification capture; it books only from the pay screen via Accessibility, dedupes by bank reference. Suggests notifications were judged unreliable. https://f-droid.org/en/packages/com.goushik.upiwallet/
- REPORTED: Koshly (Play listing) merges SMS + UPI-app alert + email per payment. https://play.google.com/store/apps/details?id=com.koshly
- Play policy on notification access: CONFIRMED the "Permissions and APIs that Access Sensitive Information" page does NOT mention NotificationListenerService or notification access (only USE_FULL_SCREEN_INTENT and the Accessibility section). https://support.google.com/googleplay/android-developer/answer/16558241
  - Generic rule there (REPORTED via search summary): request only permissions needed for features promoted in the listing. https://support.google.com/googleplay/android-developer/answer/9876821
  - No declaration form or rejection reports for notification listeners found. UNVERIFIED.
- Android 15 redaction: REPORTED (Android Authority, KDE bug tracker; not on official docs). Notifications that Android System Intelligence flags as holding a 2FA/OTP code are "sensitive"; untrusted listeners see "sensitive notification content hidden". Trusted access needs RECEIVE_SENSITIVE_NOTIFICATIONS (role|signature: OEM-signed, default launcher, wearable companions). Android 16 also redacts them on lock screen.
  - https://www.androidauthority.com/android-15-sensitive-notifications-3416414
  - https://bugs.kde.org/show_bug.cgi?id=495146
  - https://www.androidauthority.com/android-16-sensitive-notifications-lock-screen-3501564
  - Impact: only OTP-bearing notifications are redacted. A "paid to X" notification is not an OTP, so likely unaffected. UNVERIFIED on real devices.

## 2. AccessibilityService
- CONFIRMED: NOT an outright ban. Non-accessibility apps may use it with in-app prominent disclosure, affirmative consent and a Play Console declaration (with video). The policy lists "automation tools, assistants, monitoring apps" as NOT accessibility tools (so no isAccessibilityTool flag). https://support.google.com/googleplay/android-developer/answer/10964491
- CONFIRMED: apps "must use more narrowly scoped APIs and permissions in lieu of the Accessibility API when possible"; the API may not "work around ... privacy controls and notifications"; autonomous action is prohibited. https://support.google.com/googleplay/android-developer/answer/16558241
- Judgement (mine): reading other apps' payment screens when SMS already supplies the data fails the "narrower API" rule. High rejection risk. Also conflicts with a SMS-exception app's narrow-purpose posture.
- REPORTED: one developer got into Play only after removing AccessibilityService and clearing the old declaration. https://dev.to/lui61140/why-i-removed-accessibilityservice-from-my-android-app-and-finally-got-into-play-store-4i52

## 3. Email receipts / Gmail API
- CONFIRMED: restricted Gmail scopes need a Google-empanelled security assessment (CASA) if restricted data is stored or transmitted on servers; reassessment every 12 months; review "can take several weeks". No cost stated by Google. Local-only (no server) is framed as not triggering it, but standard restricted-scope verification may still apply. https://developers.google.com/identity/protocols/oauth2/production-readiness/restricted-scope-verification
- REPORTED (vendors, conflicting): cost $15k-$75k (https://truto.one/google.md); a forum post cites about $540/yr via a discounted assessor (https://groups.google.com/g/google-apps-script-community/c/XgsHT2Fr7u8); timing from 5 days (SOC2 holders) to months (https://nango.dev/docs/api-integrations/google-shared/google-security-review.md).
- Swiggy/Zomato/Amazon/Uber receipt contents: UNVERIFIED. Only a low-grade claim that Swiggy emails confirmations/receipts (angelone.in blog) and a Zomato header with order ID/time. Inspect real emails.

## 4. Bank SMS formats
- Official bank templates: none found. UNVERIFIED for HDFC "To VPA", ICICI "Info: UPI/P2M/...", Kotak, Axis P2M/P2A/MCC. Do not assume these exist.
- REPORTED samples (open-source parser docs and a blog, not bank sources):
  - SBI: "A/C X6299 debited by 356.00 on date 26Apr26 trf to Swiggy Refno ..." payee name after "trf to", no VPA. https://pub.dev/packages/upi_sms_parser
  - HDFC: "Rs.450.00 debited from A/c XX1234 on 15-APR for UPI/412839-BIGBASKET" (merchant text, no VPA). Axis: "INR 120 spent on UPI to OLA-CABS ref 339400". https://dev.to/automate-archit/automate-your-upi-transaction-tracking-60-lines-of-python-free-works-offline-5gcm (illustrative sample; may be synthetic)
  - UPI-app SMS: "paid to Mr PRADEEP KUMAR via UPI ... UPI Ref No ..." (pub.dev, as above)
- Takeaway: payee name or merchant string appears in some banks' SMS; VPA and P2M/P2A markers not confirmed anywhere. Harvest your own corpus.

## 5. Share receipt flows
- CONFIRMED (PhonePe help): History, select payment, Share (email/other). Text vs image content not stated. https://cms.phonepe.com/en/bothelp/recharge-success/how-share-receipt
- REPORTED: Paytm receipt includes amount, date, UPI reference. https://paytm.com/blog/payments/share-paytm-transaction-details-guide
- GPay share content, Android share-target payload (text vs image): UNVERIFIED. If image-only, you would need on-device OCR.

## 6. Launching UPI app scanners
- REPORTED: vendor docs list pay schemes tez://upi/pay, phonepe://pay, paytmmp://pay (payment intents, not scanners). https://docs.solidgate.com/payments/alternative-payments/apms-overview/upi/upi-intent/
- Scanner-specific deep links (phonepe://scan, paytmmp scanner etc.): UNVERIFIED, undocumented; may change or not exist.
- CONFIRMED: LauncherApps.startShortcut requires the caller to be "the current launcher (or default launcher...)" or the active voice interaction service (hasShortcutHostPermission). A normal app cannot start other apps' shortcuts. startMainActivity on non-exported activity throws SecurityException. https://developer.android.com/reference/android/content/pm/LauncherApps
- Implication: non-exported activities cannot be launched. Only exported activities or app-documented deep links can. Plain launch of the UPI app (getLaunchIntentForPackage) always works.
