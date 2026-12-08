# Switch off Scan to pay and drop the Settle up UPI hand-off — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fincy never starts or hands off a payment. Scan to pay is switched off (code kept for later), the Android build has no CAMERA permission and no scan widget, tile or shortcut, and Settle up only records a settlement the user made themselves.

**Architecture:** One app-level switch, `scanToPayAvailableProvider` (a plain `Provider<bool>` returning `false`), hides every scan entry point and sends the `/scan` routes to Home. Tests override it to `true` so the kept scan code stays covered. The Android manifest stops declaring the scan components and strips the plugin's CAMERA permission with `tools:node="remove"`; the Kotlin classes, Pigeon methods, engine scan matching and schema v5 stay untouched. Settle up loses "Pay via UPI" for good (#93).

**Tech Stack:** Flutter (Riverpod, GoRouter, gen-l10n), Android manifest merger, Kotlin, Swift.

**Spec:** `docs/DECISIONS.md` #92 (Scan to pay disabled; nothing adds a step to the payment journey), #93 (Settle up is a manual record only), #94 (switched off, not deleted; no CAMERA permission, no widget, tile or shortcut). Background: `docs/research/2026-12-08-payment-categorisation-strategy.md`.

## Global Constraints

- Coverage stays 100% on app `lib/` and on the engine. `npm run analyze` (fatal infos) clean. `dart run tool/gen_contract.dart --check` clean. Gradle `:app:testDebugUnitTest` passes.
- Generated files are never hand-edited (`flutter gen-l10n`, `dart run tool/gen_contract.dart`).
- Do not delete scan code, the Pigeon scan/UPI methods, the engine scan matching or `scan_intents`. Do not change the Drift schema.
- Keep `flutter_deeplinking_enabled=false` (Android) and `FlutterDeepLinkingEnabled=false` (iOS). Keep the `upi`/`pay` `<queries>` entry (the scan hand-off needs it when re-enabled; `COMMON_FOOTSHOTS.md` "UPI apps invisible to Fincy").
- Keep `url_launcher` and `urlOpenerProvider`, and the "My UPI IDs" strings (`upiTitle`, `upiEmpty*`, `upiSelfNote`).
- Do not edit old rows in `docs/DECISIONS.md`. Do not launch an emulator, simulator, device or the app.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **No scan path reachable when off.** Home chooser, Settings, the gesture guide, a typed or restored `/scan` or `/scan-guide` location, and a launch route from an old pinned shortcut or the iOS App Intent must all land on Home with the switch off. Pinned in Task 1.
2. **Merged manifest.** The release APK's merged manifest has no `android.permission.CAMERA`, no `uses-feature android.hardware.camera`, no `ScanWidgetProvider`, no `ScanTileService` and no `android.app.shortcuts` meta-data. Checked in Task 1 with `aapt2 dump`/`apkanalyzer` or the merged manifest file.
3. **Switch on still works.** With the override `true`, every existing scan test passes unchanged, so turning it back on is one line plus the manifest entries.
4. **Settle up record path.** "I paid" / "They paid" still record and update balances, with no UPI ID field and no resume prompt. Pinned in Task 2.
5. **Lock.** Removing `lockSuspendedProvider` (if only Settle up's UPI hand-off used it) leaves lock-on-resume as before.

---

### Task 1: Scan to pay off switch and Android build without camera or scan entry points

**Files:**
- Modify `mobile/lib/app/scan_to_pay.dart`: add `final scanToPayAvailableProvider = Provider<bool>((ref) => false);` with a doc comment citing #92/#94 and saying how to turn it back on (return `true`, restore the manifest entries listed in `ARCHITECTURE.md`).
- Gate on it (when `false`): Home chooser Scan action (`lib/features/shell/chooser.dart`, `shell_page.dart` `scanOn`), Settings › Scan to pay section and row (`lib/features/profile/settings_pages.dart`, `settings_extra_pages.dart`), the `/scan` and `/scan-guide` routes (router redirect to `Routes.home`), and the launch route in `lib/app/app.dart` (ignore `consumeLaunchRoute` results that point at scan; do not call the host if that is simpler, but keep the call path covered).
- Tests: a shared test override setting `scanToPayAvailableProvider` to `true` wherever existing scan, chooser and settings tests need scan (`scan_test.dart`, `gesture_guide_test.dart`, `upi_app_choice_test.dart`, chooser/settings/app tests); new tests for the off state (Review Focus 1): chooser has no Scan action, Settings has no Scan to pay section, `/scan` and `/scan-guide` go to Home, a `/scan` launch route starts on Home.
- `mobile/android/app/src/main/AndroidManifest.xml`: add `xmlns:tools`; replace the CAMERA permission with `<uses-permission android:name="android.permission.CAMERA" tools:node="remove"/>` (the `mobile_scanner` plugin declares it); remove the camera `uses-feature`, the `android.app.shortcuts` meta-data, the `ScanWidgetProvider` receiver and the `ScanTileService` service. Leave a short comment naming #94 and `ARCHITECTURE.md` for re-enabling. Keep the Kotlin classes, resources and their unit tests.
- iOS: in `Runner/ScanIntent.swift`, stop exposing the App Intent to Siri, Shortcuts and the Action button while scan is off (remove `FincyShortcuts`' shortcut or mark the intent not discoverable); keep `ScanLaunchFlag` (used by `ContractHost.swift`). Keep `NSCameraUsageDescription` (the linked camera code needs it for App Store review). iOS is unbuilt here; keep the change minimal and note it.

**Interfaces:**
- Produces: `scanToPayAvailableProvider` (`Provider<bool>`, `false`).

- [ ] **Step 1:** Write the off-state tests listed above; run `flutter test` on them. Expected: FAIL.
- [ ] **Step 2:** Add the provider and the gates; add the `true` override to the existing scan-dependent tests.
- [ ] **Step 3:** Edit the manifest and the iOS intent.
- [ ] **Step 4:** From `mobile/`: `flutter analyze --fatal-infos`, `flutter test --coverage && dart run tool/check_coverage.dart`, `dart run tool/gen_contract.dart --check`, `cd android && ./gradlew :app:testDebugUnitTest :app:processReleaseMainManifest`, then confirm the merged manifest (`android/app/build/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml` or the path Gradle prints) has none of: `android.permission.CAMERA`, `android.hardware.camera`, `ScanWidgetProvider`, `ScanTileService`, `android.app.shortcuts`. Expected: all pass, 100%.
- [ ] **Step 5:** Commit `feat(scan): switch Scan to pay off; drop camera permission and scan entry points (#92, #94)`.

### Task 2: Settle up is a manual record only

**Files:**
- Delete: `mobile/lib/features/splits/pending_settle.dart`, `mobile/test/features/splits/pending_settle_test.dart`; `mobile/lib/features/splits/upi.dart` if nothing else uses `upiPayUri` / `isValidVpa` (move `urlOpenerProvider` next to `url_opener.dart` if it lives in `upi.dart`).
- Modify: `lib/features/splits/settle_page.dart` (remove the "Their UPI ID" field, "Pay via UPI", `_payViaUpi`, `_askPaid`, `_PaidDialog`, resume and retry handling, `_upiId`, `_vpaOk`; keep `_record` and the record buttons), `lib/features/home/home_page.dart` (resume "Did you pay?" prompt), `lib/app/local_data.dart` (`PendingSettleStore` clear), `lib/features/lock/app_lock.dart` (`lockSuspendedProvider` and its condition, if Settle up was its only user), `lib/l10n/app_en.arb` (`splitsPayUpi`, `splitsUpiId`, `splitsNoUpiApp`, `splitsUpiNote`, `splitsUpiHint`, `splitsPaidConfirmTitle`, `splitsPaidYes`, `splitsPaidNo`, only where unused elsewhere); regenerate l10n.
- Tests: `test/features/splits/settle_test.dart` (drop UPI cases, keep record cases), lock and home tests that covered the pending prompt.

- [ ] **Step 1:** Add `settle up offers no UPI payment` to `settle_test.dart`: the screen shows the record-paid and record-received actions and no "Pay via UPI" or UPI ID field. Run it. Expected: FAIL.
- [ ] **Step 2:** Remove the code listed above.
- [ ] **Step 3:** From `mobile/`: `flutter gen-l10n`, `flutter analyze --fatal-infos`, `flutter test --coverage && dart run tool/check_coverage.dart`. Expected: all pass, 100%.
- [ ] **Step 4:** Commit `refactor(splits): settle up records only, no UPI hand-off (#93)`.

### Task 3: Docs and site

- `docs/ARCHITECTURE.md` §2: the Scan to pay row says "switched off (#92, #94): code kept behind `scanToPayAvailableProvider`"; list exactly what to restore to turn it back on (provider `true`; manifest: CAMERA permission without `tools:node="remove"`, camera `uses-feature`, `android.app.shortcuts` meta-data, `ScanWidgetProvider`, `ScanTileService`; iOS App Shortcut). Settle up lines (§2, §11, §13): manual record only (#93).
- `docs/SECURITY.md` §3.1 settle line and §8 scan row; `docs/GOOGLE_PLAY_COMPLIANCE.md` §2.6, §3 rows, §3.2 (camera no longer requested; ML Kit stays linked but never runs while off — note for the Data safety form), §4 checklist; `docs/REVIEW_CHECKLIST.md`, `docs/TESTING_CHECKLIST.md` scan sections (mark "only when re-enabled"); `docs/COMMON_FOOTSHOTS.md`: add "UPI intents from another app are refused for P2P and non-verified merchants (NPCI OC-76A, 2024-04-01)".
- `docs/PROJECT_OVERVIEW.md`: settle-up and Scan to pay lines (owner decided #92-#94).
- `site/privacy.html` (Scan to pay section: remove or mark not offered), `site/index.html`, `site/terms.html` (settling no longer opens a UPI app).
- `docs/superpowers/specs/2026-12-07-scan-to-pay-design.md`: first line "Switched off by decisions #92 and #94 (2026-12-08); code kept for a later re-enable."
- `docs/STATUS.md`: Built, In progress, Next up (on-device categorisation per the strategy doc), session log.

- [ ] **Step 1:** Edit; keep each change short.
- [ ] **Step 2:** Commit `docs: scan to pay switched off, settle up manual (#92-#94)`.
