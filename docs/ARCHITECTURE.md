# Fincy — Architecture

> **Status:** The Phase 0 architecture was approved on 2026-11-09. The repo is a monorepo (`mobile/` Flutter app, `backend/` Node). On 2026-12-05 the backend stack changed from FastAPI to Node + Express + TypeScript (see §11 and `DECISIONS.md` #12). The backend scaffold, the engine foundation, app milestone 1 (app shell, encrypted ledger, Android SMS history import) and app milestone 2 (real services and the new screens, on branch `feat/app-milestone-2`, pending final review and merge) and the smart ledger (bank coverage, self-transfers, merchants, patterns, on branch `feat/smart-ledger`, final review pending) are built (§2). Everything below is the approved design and is **(planned)** until §2 says it is built. When code and this document disagree, fix whichever one is wrong.

## 1. High-level shape

```
┌─────────────────────────────── Android device ───────────────────────────────┐
│                                                                              │
│  Native Kotlin (android/)            Flutter app (lib/, thin)                │
│  ┌──────────────────────────┐        ┌─────────────────────────────────────┐ │
│  │ SmsReceiver, Notification│        │ UI (features/) + Riverpod providers │ │
│  │ listener                 │        │ android_bridge  (sole Pigeon user)  │ │
│  │  → IngestGate            │ Pigeon │ sync_worker     (sole dio user)     │ │
│  │  → encrypted PendingQueue│◀──────▶│            │ one facade             │ │
│  │ WorkManager drain/catch- │contract│ ┌──────────▼────────────────────┐   │ │
│  │ up, headless engine host │        │ │ packages/fincy_engine (pure   │   │ │
│  │ InboxReader (SMS store)  │        │ │ Dart): parse, reconcile,      │   │ │
│  └──────────────────────────┘        │ │ classify, store. OWNS the DB  │   │ │
│                                      │ └───────────────────────────────┘   │ │
│                                      └──────────────────┬──────────────────┘ │
└─────────────────────────────────────────────────────────┼────────────────────┘
                                                          │ SyncEnvelope only
                                                          ▼ (HTTPS, no raw text)
                                     ┌──────────────────────────────────────┐
                                     │ Backend (planned): Node + Express    │
                                     │ modular monolith, PostgreSQL, Redis  │
                                     └──────────────────────────────────────┘
```

**Core idea:** Native code only filters and queues messages. One pure-Dart engine package turns them into a ledger and is the only writer of local state. The backend receives only normalised transaction data. Fincy stores no raw message text anywhere. The phone's own SMS store is the archive for re-parsing.

**In one sentence:** Source events and their extracted facts are the only inputs. Transactions, links, classifications and totals are derived from them, and each has exactly one writer. User decisions are a separate, authoritative layer that is merged in at read time.

## 2. Current state

| Area | State |
|---|---|
| Repo | Monorepo: Flutter app in `mobile/`, Node backend in `backend/`, shared `docs/`. Root `package.json` holds convenience scripts only (no npm workspaces). |
| Flutter app | Built (milestone 1, 2026-12-06): design tokens and theme (`lib/app/theme/`), shared widgets, GoRouter shell with floating nav, live Home and transaction detail, Insights/Budgets/Splits built with honest placeholders (#54), onboarding with the SMS disclosure and history import (`lib/features/onboarding/`, `lib/app/import_controller.dart`), catch-up on every open (`ImportController.start()` runs only for a signed-in user who is Ready or in first-run setup, never while signed out or locked and so never after an account delete; it does not write the first-run flag (only the onboarding steps finish the first run); `stop()` ends a run before a wipe), a clock refresh on every resume and at IST midnight (`nowProvider` is invalidated in `import_lifecycle.dart`), Home shows a "Couldn't check new messages" banner with Try again when the import failed and the ledger has rows (`home_page.dart`), a `StartupErrorApp` with Try again when `startApp` fails (`lib/app/startup_error_app.dart`), debug sample loader (debug builds only, `lib/dev/`). The ledger DB is encrypted with SQLite3MultipleCiphers; the key lives in flutter_secure_storage with `resetOnError` off; a key read that throws is retried 3 times (200 ms, 400 ms), then `KeyStoreUnavailable` gives a startup error with Try again and Start fresh; only an absent or corrupt key, or a confirmed Start fresh, resets the ledger (the unreadable ledger is set aside) (`lib/app/bootstrap.dart`, `key_store.dart`, #56, #60). Android only for ingestion; iOS shows the shell and manual data. Platforms: Android, iOS. Package `com.fincy.fincy`. 100% line coverage gate on hand-written `lib/` (`tool/check_coverage.dart`).<br>**Smart ledger UI (2026-12-07, `feat/smart-ledger`):** supported-banks screen and "Request my bank" in onboarding (step `banks`, stored by name) and profile; self-transfer, card-bill and "unsure" labels, filters and fixes in Home and transaction details; "Your patterns" in Insights (free tier); rescan wording on the import screen. Scan to pay app side (Task 20, #89; switched off since 2026-12-08, #92 and #94, see the Scan to pay row): `/scan` (`lib/features/scan/scan_page.dart`, camera behind `ScanCamera`, `mobile_scanner` plus `image_picker` for the gallery), `/scan-guide` (gesture guide), a Home chooser action and Settings > Scan to pay (switch in the key store, `lib/app/scan_to_pay.dart`). Spec `docs/superpowers/specs/2026-12-07-scan-to-pay-design.md`.<br>**Milestone 2 (built 2026-12-06 on `feat/app-milestone-2`, pending merge):** the app talks to the backend through `ApiClient` (`lib/app/api/`: one shared refresh on 401, refresh 401 clears the session, network and 5xx keep it, `SessionStore` in the Keystore-backed `KeyStore`). Auth state is sealed `SignedOut | Onboarding(step) | Locked | Ready` (`lib/app/auth/`); `authRedirect` and `AuthRouting` drive GoRouter from it (§11 "App auth flow"). Features: sign-in and OTP, first run, app lock, Home (header with orb avatar, search, bell; greeting), Insights, Budgets (+ new budget), Splits (groups, new group, people, split, countdown, limit, settle), transactions list, in-memory inbox, profile and settings (sign out, sign out everywhere, delete account, theme System/Dark/Light/Auto, lock, registry opt-in, rules, categories), year, milestones, paywall, trends, recurring (`lib/features/`). Group invite and join are built (`lib/features/splits/`): "Invite with a code" on the group screen (`/group/:id/invite`: code, expiry, Share, Copy, Revoke) and "Join a group" on the Splits tab (`/groups/join`, 8-character code). Account delete re-verifies the phone in the app (`/reverify`, `OtpPage(reverify: true)`): the user types the number (`/v1/me` returns it masked), a Firebase OTP is sent to it, the fresh ID token goes with `DELETE /v1/me`, and Firebase is signed out afterwards. Shared widgets: Orb (fragment shader `shaders/orb.frag`), Rings, DotArc, DotDigits, LockedCard, FullScreenGate, `FincyFlight`. One category set in `lib/app/categories.dart` (14 general categories: the contract's 12 plus `health` and `investments`). Providers: `authStateProvider`, `entitlementProvider` (real; Free until a verified entitlement token), `entitlementControllerProvider`, `purchaseControllerProvider`, `profileProvider`, `referralProvider`, `rulesProvider`, `budgetUsageProvider`, `groupsProvider`, `balancesProvider`, `pendingPeopleProvider`, `themeModeProvider`, `appLockProvider`, `moneyRippleProvider`, `clockProvider` (minute tick; `nowProvider` is still the day-level clock), `userNameProvider`. **Entitlement cache:** the signed token is checked on the phone (Ed25519, public key via `--dart-define=FINCY_ENTITLEMENT_PUBLIC_KEY`; the default placeholder verifies nothing, so builds stay Free); `PremiumLifecycle` refreshes at start, on resume and on sign-in; the token must carry the signed-in user's id; offline grace is 72 h judged against a high-water time that only backend times raise (`SECURITY.md` §4); sign-out clears token and owner. **Ripple and clock:** `moneyRippleProvider` fires only for new entries newer than the latest seen and within 10 minutes of the clock, batch of at most 5, so a backfill is silent; the Auto theme is light 06:00-17:59 IST. User-scoped providers watch the signed-in state, and device-only pending split people are keyed per user (`pending_people_<userId>`) and wiped on explicit sign-out, account delete and fresh install (not on a forced 401 sign-out). **Sign-out and user-switch wipe policy** (`lib/app/local_data.dart`): an explicit sign-out warns, then wipes the local ledger, budgets, rules, pending people, entitlement cache and first-run flag and signs the Firebase and Google SDKs out; a forced sign-out (session expiry) keeps the data. The key store holds a data owner key (`data_owner`): after a successful sign-in and before the app is entered, a different user than the owner wipes first (same wipe, plus a one-time Home notice), the same user keeps the data. An unreadable owner key never wipes: sign-in stops with a retry, the app is not entered and the session is dropped (a key-store error must not delete user data, `COMMON_FOOTSHOTS.md`). A new account (`isNew`) always goes through onboarding. Android build pins `permission_handler_android` 13.0.1 via `dependency_overrides` (14.x needs AGP 9; the project is on AGP 8.11.1) and uses Kotlin Gradle plugin 2.3.20 (firebase-bom 35.1 metadata). Packages: firebase_core, firebase_auth, google_sign_in, sign_in_with_apple, local_auth, truecaller_sdk, permission_handler, sms_autofill, crypto, http, uuid, url_launcher, in_app_purchase, in_app_purchase_android (Play offer selection), share_plus, cryptography. Raw SDK calls are in `lib/app/platform_services.dart` and `in_app_store_service.dart`; decision logic is kept in covered files. |
| Engine package | Built in `mobile/packages/fincy_engine`: `Paise` money and IST time helpers, `RawText`, parser (non-financial classifier plus 74 templates for 26 banks from `mobile/assets/parser/bundle.json`, bundle v2; hyphenless sender gate; generic "unsure" fallback; companion-SMS merge), Drift store, event identity, reconciliation by shared reference, and the `FincyEngine` facade (`open`, `gatePolicy`, `ingest`, `backfill`, `catchUp`, `importState`, `watchLedger`, `monthSummary`, `close`), the `SmsArchive` port and the gate policy. Drift schema v4 (v3 added `budgets` and `category_rules`; v4 is the smart ledger; v1-v4 are dumped with migration tests). Milestone 2 engine API: `budgets()`, `setBudget({category?, monthlyPaise})` (0 removes), `budgetUsage(year, month)` (IST month, debits only, null category = overall), `recurring()` (same UPI id or payee, amounts within +-10% of the median, at least 3 distinct IST months), `rules()`, `upsertRule(pattern, category)`, `removeRule(pattern)`, `addManualExpense({amount, occurredAt, label, category})` (a typed-in spend stored with bank `manualBank`, payee = label; a non-default category is kept by an insert-or-ignore rule on the label, so an existing user rule wins; amount must be positive) (patterns trimmed, lower-cased, whitespace collapsed; a UPI-id rule beats a payee rule), `LedgerEntry.category` (rule match, else `other`; `watchLedger()` re-emits on rule changes) and `wipe()` (erases the ledger, budgets and rules; the user's own sign-out, after a warning, and account delete call it; a forced sign-out keeps the data). Gated by 100% line coverage (`tool/check_coverage.dart`). Smart ledger (schema v4: tables `txn_classification`, `user_decisions`, `pattern_candidates`; built 2026-12-07 on `feat/smart-ledger`): the bundle carries a `banks` list that feeds both the parser and the supported-banks screen; the gate accepts senders with or without hyphens; `seenBankIds()` and `unreadSenderCount()` (sender codes only, from stored source events) feed the supported-banks screen and "Senders we can't read yet"; `mobile/assets/parser/merchants.json` holds 357 merchants (v1). `classifyAll` is the only writer of `txn_classification` and `pattern_candidates`. It runs after `ingest`, `backfill`, `catchUp` and every user decision (`setCategory`, `setTransfer`, `confirmLooksRight`, `setUserName`, `reclassify`, rule changes, manual expenses). `LedgerEntry.ledgerClass` is the effective class (it can be `transfer`); the stored `transactions.ledger_class` stays the ingest result. Category precedence: user payment category, user payee rule, transfer, merchant, confirmed pattern (P2P spend only), keyword, `other`. Budgets, `recurring()` and `monthSummary` count effective `spend` and `income`. Patterns: `watchPatterns()` (suggested, confirmed, off, insight; never dismissed), `confirmPattern(id, {category})`, `dismissPattern(id)`, `turnOffPattern(id)`; status writes go through `setPatternStatus` in `classify_all.dart`. After a bundle update `needsRescan()` is true when the backfill finished earlier under an older bundle, and `rescan(archive)` reads the inbox again without touching the backfill cursors: messages already stored are skipped, `unknown` and `rejected` skeletons that now parse are upgraded in place, no transaction id changes, and `bundleVersionScanned` is set when it ends (a backfill that finishes sets it too). `FincyEngine.open` makes no queries; before the first read or write, `_ensureClassified` runs `reclassify()` when some transaction has no classification row (a cancelled import skips its classify). Not yet: notifications and proximity matching (other than the companion merge), refunds and reversals, sync, export and erase. |
| Native Android | Built: Pigeon contract (`pigeons/platform_contract.dart`, `gen_contract` fingerprint), `IngestGate`, `InboxReader` (content-resolver paging of the SMS inbox), SMS permission resolver, `ContractHost`; Gradle unit tests. Not yet: `SmsReceiver`, `PendingQueue`, drain workers, notification listener, `AccessMonitor`. |
| Scan to pay (built 2026-12-08, `feat/smart-ledger`, #89; **switched off 2026-12-08, #92 and #94**) | **Switched off:** NPCI OC-76A makes UPI apps refuse P2P and non-verified merchant payments that another app starts. The code stays behind `scanToPayAvailableProvider` (`lib/app/scan_to_pay.dart`, a `Provider<bool>` that returns `false`). While it is `false`: no Home, Settings or gesture-guide entry, `/scan` and `/scan-guide` go to Home, a launch route that points at scan lands on Home, and the iOS App Shortcut is not exposed. The Android manifest strips `CAMERA` (`tools:node="remove"`, because `mobile_scanner` declares it) and declares no camera `uses-feature`, no `android.app.shortcuts` meta-data, no `ScanWidgetProvider` and no `ScanTileService`. The Kotlin classes, Pigeon methods, engine scan matching and schema v5 stay. **To turn it on again:** make the provider return `true`; in the manifest restore `CAMERA` and the camera `uses-feature` (`required=false`) without `tools:node="remove"`, drop the `tools:node="remove"` on ML Kit's `MlKitInitProvider`, restore the `android.app.shortcuts` meta-data, `ScanWidgetProvider` and `ScanTileService`; expose the iOS App Shortcut again; redo `GOOGLE_PLAY_COMPLIANCE.md` §3.2. What the kept code does: Engine: `parseUpiQr` (UPI URI and Bharat QR with mandatory CRC; rejects repeated keys, odd key names, a fragment, control characters, userinfo; a scanned UPI URI is forwarded as scanned and a Bharat QR is converted to a `upi://pay` URI from its parsed fields), a Dart-const MCC table (38 codes), `scan_intents` (schema v5), classification precedence userTxn > userRule > transfer > scan > merchant > pattern > keyword. App (`lib/features/scan/`): scan screen (`mobile_scanner`, bundled on-device ML Kit model, which sends SDK diagnostics but never images; `image_picker` with the Android system photo picker for gallery; the chosen picture is deleted right after it is read), opens without the app lock but closing while locked goes to `/lock`, Home chooser action, Settings switch (default on) and gesture guide. Platform: Pigeon `listUpiApps`, `openUpiPayment(uri, packageName?)` (`upi` scheme only; with a package it opens that app via `setPackage`, without one the chooser when no default; UPI apps are found with `queryIntentActivities`, which needs the `upi`/`pay` `<queries>` entry) and `consumeLaunchRoute`; default UPI app (#91): the first scan asks with a "Pay with" sheet, the pick is kept in the key store (`scan_upi_app`), Settings › Scan to pay changes it, an uninstalled pick asks again (`lib/features/scan/upi_app_choice.dart`); full-screen scanner with translucent floating controls and a pulsing aim frame (`scan_frame.dart`, `lib/app/theme/scan_tokens.dart`), whole-picture detection, QR only, `DetectionSpeed.unrestricted`; Android home-screen widget (`ScanWidgetProvider`, immutable explicit `PendingIntent` to `MainActivity` with the scan extra), Quick Settings tile, static shortcut `fincy://scan` (targets `MainActivity` explicitly, no VIEW or BROWSABLE filter, so no web link can fire it); no launcher alias (#90), `CAMERA` (camera feature not required), Flutter deep linking disabled; iOS App Intent "Scan to pay" (iOS 16+, written without Xcode, unbuilt), `NSCameraUsageDescription`, `FlutterDeepLinkingEnabled` false. Deferred: iOS 18 Control Center control (needs a widget extension). |
| Backend | **Milestone 2 built on `feat/app-milestone-2` (2026-12-06, pending merge):** Express 5 + TypeScript on PostgreSQL via MikroORM 7 with an explicit, ordered migration list (`src/db/migrations/index.ts`) and a test that fails if entities and migrations drift. Modules (`src/modules/`): `auth` (Firebase ID token and Truecaller code verification, own Ed25519 sessions, refresh rotation, logout, logout-all, `/v1/me`, account delete), `users` (users, devices), `billing` (Play and App Store verification, webhooks, entitlements, signed entitlement token, daily reconcile), `splits` (groups, splits with the server-enforced daily limit and countdown ticket, balances, settlements, group invites and join by code), `referrals`, `registry` (UPI category votes, k-anonymity), `wiring.ts` (the default cross-module hooks: splits read `billingEntitlements`, `referralOnNewUser`, `cleanupDeletedAccount`). `src/http/` holds the `/v1` router (`V1Deps { auth?, splits?, billing? }`), access tokens, `requireAuth`, errors with correlation ids and PostgreSQL rate limiting (`rate-limiter-flexible`, table `rate_limits`). pg-boss (on the same PostgreSQL) runs the daily billing reconcile (`billing-reconcile`, 03:00). Migrations in order: `20261206000000_init`, `000100_rate_limits`, `000500_users_devices`, `001000_auth`, `002000_billing`, `003000_splits_referrals`, `003100_settlement_group`, `004000_registry_votes`, `005000_group_invites`, then (smart ledger) `20261207000100_bank_requests` (module `bank-requests`: `POST /v1/bank-requests`, typed bank name only, 5 per user per day, deleted with the account) and `20261207000200_registry_categories` (adds `health` and `investments`). Docker Compose runs PostgreSQL (host port 5433); CI uses a service container. Tests are Vitest with a fresh migrated database per file and a 100% coverage gate. Not yet: deployment (AWS Mumbai when deployed), Redis, multi-device sync, backup, export, consent records, global merchant intelligence beyond the registry, push delivery. |
| CI | `.github/workflows/ci.yml`: `engine` (generated Drift code current, analyze, 100% coverage gate), `mobile` (analyze, `gen_contract --check`, test with the 100% coverage gate, Gradle unit tests on Java 17) and `backend` (typecheck, test) jobs on push and pull request to `main`. |
| Docs | Overview, status (session handoff), decision log, coding rules, architecture (Phase 0 approved), Google Play compliance, checklists, footshots. |

## 3. Repository layout (planned)

Paths in this section are relative to `mobile/`. The backend is in `backend/` (see §11).

**Stack:** Flutter, Dart, Riverpod, GoRouter, Dio, Drift + SQLite encrypted with SQLite3MultipleCiphers (#56), flutter_secure_storage, Pigeon (platform contract). Built: all except Dio (sync is planned).

```
packages/fincy_engine/          PURE DART. pubspec: drift, meta, crypto. NO flutter, dio, dart:ui.
  lib/fincy_engine.dart         the only public import; explicit `show` lists
  lib/src/engine.dart           FincyEngine facade (see below)
  lib/src/ports.dart            EventInbox/DrainSession, SmsArchive: what a platform must provide
  lib/src/domain/               money, time (OccurredAt), ids, direction, facts, transaction,
                                ledger (LedgerClass), category, decision (UserDecision), provenance
  lib/src/privacy/              RawText, closed-enum Log, Skeleton
  lib/src/ingest/               event_identity
  lib/src/parse/                parser, message_classifier, gate_policy, bundle, templates, reparse
  lib/src/reconcile/            reconciler (pure), neighborhood, matching (MatchPolicy), lifecycle,
                                relations, field_merge, plan
  lib/src/classify/             classifier (8 levels), policy, calibration, merchant
  lib/src/pipeline/             ingest, settle, reprocessor, decisions
  lib/src/store/                Drift tables + views, ledger_store, queries, lifecycle registry, consents
                                (built: `tables.dart`, `database.dart`; the rest is planned)
  lib/src/sync/                 wire (SyncEnvelope), outbox
lib/                            Flutter app, THIN
  main.dart, background_main.dart   UI and headless entrypoints, one bootstrap
  app/bootstrap.dart            builds the DB executor and keys, opens the engine (sole drift import); key read errors retry, then `KeyStoreUnavailable` (never a silent reset)
  app/providers.dart            Riverpod over engine streams and the one command door
  app/theme/                    design tokens: ColorScheme, FincyColors, TextTheme, Space, Radii, Durations (UI_RULES.md)
  app/format.dart               the one money and date formatter (₹ Indian grouping, IST)
  widgets/                      shared Fincy components (FincyScaffold, AmountText, states, ...)
  platform/android_bridge.dart  implements the engine ports; sole Pigeon importer; sole RawText creator
  sync/sync_worker.dart         sole dio importer; sends engine-projected SyncEnvelopes
  features/                     UI only (onboarding, dashboard, transactions, review, settings)
pigeons/platform_contract.dart  the ONE source for both sides of the platform contract
assets/parser/                  per-bank template bundle (JSON) + synthetic fixtures
tool/                           gen_contract (fingerprint), fixtures runner, ci.sh
```

**Built so far** (the rest of the tree above is planned): `domain/` counterparty, money, time, transaction; `privacy/` raw_text; `ingest/` incoming_sms, event_identity; `parse/` bundle, outcome, parser, gate_policy; `reconcile/` reconciler; `store/` database, tables; `pipeline/` ingest, history import (backfill, catch-up, cursors); `ports.dart` (`SmsArchive`); `engine.dart`. In the app: `app/` (bootstrap, key_store, providers, router, import_controller, import_lifecycle, onboarding_flag, format, theme), `widgets/`, `features/` (home, insights, budgets, splits, transaction, shell, onboarding, add: the manual Add expense screen at `/add`), `platform/android_bridge.dart` and generated `contract.g.dart`, `dev/` (debug sample loader). The built public surface is `open`, `gatePolicy`, `ingest`, `backfill`, `catchUp`, `importState`, `watchLedger`, `monthSummary`, `close`. `drain`, `queries`, `apply` and the rest of the surface below are still planned.

**FincyEngine public surface:** `open`, `gatePolicy`, `drain(EventInbox)`, `catchUp(SmsArchive, …)`, `reparseStale`, `ingestStructured`, `queries`, `apply(UserDecision)`, `consents`, `sync`, `exportAll`/`eraseAll`, `notifyExternalWrite`, `close`. The engine exposes no `parse`, `reconcile` or `classify` method. Callers hand it events and read back a ledger.

**Rules (enforced by architecture tests and `--fatal-infos` in CI, not by review):**

- The engine never imports Flutter, dio or `dart:ui`. Inside the engine, the pure modules (`domain`, `parse`, `reconcile`, `classify`, `ingest`) never import `store/` or `pipeline/`.
- The app cannot import `package:fincy_engine/src/...` (`implementation_imports: error`). `RawText.reveal`, `Skeleton.rehydrate` and `CounterpartyName.tryFrom` are `@internal`.
- Only `android_bridge.dart` talks to native code. Only `sync_worker.dart` imports dio. Only `bootstrap.dart` imports drift (for the executor).
- The UI never reads platform channels or the DB directly. It uses providers over `engine.queries` and `engine.apply`.
- Analyzer diagnostics are not compile errors, so CI must run `dart analyze --fatal-infos` / `flutter analyze --fatal-infos` and the architecture tests.

## 4. Native Android module (partly built)

**Built (milestone 1):** `IngestGate`, `InboxReader` (with `InboxSource` and `ContentResolverInboxSource`), `SmsPermissionResolver` and the Pigeon `ContractHost`. **Still planned:** `SmsReceiver`, `PendingQueue`, drain workers, the notification listener and `AccessMonitor`.

Location: `android/app/src/main/kotlin/com/fincy/fincy/`. Native code filters and forwards. It has no parsing knowledge.

- **Live SMS (`SmsReceiver`):** calls `goAsync()`. Then, on a background executor (`IngestIo`), it runs `IngestGate`, appends the event to `PendingQueue` and calls `Schedules.kickDrain`, and finally `finish()`. It does no parsing and starts no engine.
- **`IngestGate`:** fails closed until Dart has pushed a policy. It admits only alphanumeric senders, so phone-number senders never have their body read. The body must contain a currency token and match no credential (OTP) shape. The gate rules come from the Dart bundle (`GatePolicy`) through `applyGatePolicy`. This is one list, and the Dart classifier enforces the same credential shapes.
- **`PendingQueue`:** an AES-GCM SQLite queue with an AndroidKeyStore key and a 72 h TTL. A row is deleted when Dart acks it. Rows carry their own schema version, because Pigeon's codec is not a storage format.
- **Drain:** WorkManager with `APPEND_OR_REPLACE` (not `KEEP`). `DrainWorker` pings the UI engine if one is attached. Otherwise it starts a headless FlutterEngine on `fincyBackgroundMain`, if `HEADLESS_DRAIN_ENABLED` is set. When that is off, draining and catch-up wait for the next app open. Dart pulls with a process-wide drain lease plus per-row claim leases, and acks each row after its DB commit. A headless write ends with `ledgerChangedElsewhere`, which makes the UI engine call `notifyExternalWrite()`.
- **Historical scan (`InboxReader`):** stateless paging of `Telephony.Sms` by `_id`. Dart owns the cursors (backfill newest-first, catch-up high-water mark) and saves each one in the same DB transaction as the event it covers. Android reuses the `_id` of a deleted newest message (no `AUTOINCREMENT`), so each catch-up first runs an overlap probe over the `catchUpOverlap` (50) ids below the high mark, then reads strictly above it. An inbox row's identity is (inbox `_id`, received time), not `_id` alone (#59). The high mark itself only moves up. The probe's own page is not added to the run counts and it writes no cursor. It skips non-financial messages, so `ingest_stats` does not change, and ignores duplicates. A new message the probe ingests counts like any other.
- **NotificationListenerService:** optional and separately consented. It reads only allowlisted payment and bank packages and goes through the same gate and queue. The allowlist never includes SMS apps: Play forbids deriving SMS data through other APIs (`GOOGLE_PLAY_COMPLIANCE.md` §2.4).
- **Revocation:** receiver and listener components ship `enabled="false"`. They are enabled on consent and disabled on revocation, so the OS stops delivery and the queue is purged. `AccessMonitor` checks on every resume.
- **Kotlin types that hold message text are never `data class`.** A generated `toString` would print the body. Pigeon emits `data class` DTOs, so text-carrying DTOs are built only in `contract/ContractHost.kt` and converted right away.

> **Release gate:** `READ_SMS` / `RECEIVE_SMS` are restricted by Google Play policy. Production use needs Play approval. Fincy applies under the "SMS-based money management" exception, requesting only `READ_SMS` and `RECEIVE_SMS`. See `GOOGLE_PLAY_COMPLIANCE.md`.

## 5. Platform contract (built)

- `pigeons/platform_contract.dart` is the single source. Pigeon generates the Dart codecs and the Kotlin interfaces, so a renamed method fails Kotlin compilation instead of failing at runtime.
- `tool/gen_contract.dart` stamps a SHA-256 of the contract into both outputs. CI runs it with `--check`. At startup, `handshake` compares the two stamps and throws `ContractMismatch` when they differ.
- `excludeFromBackup(path)`: iOS sets `isExcludedFromBackup` on the file (a missing file is ignored, errors carry a code only); Android is a no-op because `allowBackup=false`. Bootstrap calls it after opening the ledger, for `fincy.db` and any `-wal`, `-shm` and `-journal` files that exist (#60). Best effort: a failure does not block launch.
- Data goes up as raw candidates (wrapped in `RawText` in `android_bridge.dart`). Config goes down: the gate policy and source enable/disable.

## 6. Ingestion pipeline (built; live SMS and notifications planned)

```
EventInbox / SmsArchive / StructuredEvent (AA, future)
 → Parser.parse (pure, Isolate.run): sender → classify FIRST → bank template → safety checks
     → (no template, known bank sender or account mask) generic fallback, marked unsure; from an unlisted sender it is held in `needsReview` too
     → Parsed(facts) | NonFinancial(kind) | Rejected(reason) | Unknown(reason)
 → per event, ONE write unit (IMMEDIATE transaction):
     consent check → NonFinancial: counter only, no row → EventIdentity (dedupe)
     → insert text-free source event → reconcile (pure) → apply plan; then `classifyAll` (§8)
 → ack (live) or cursor advance (scan), only after commit
```

- **Every message ends in exactly one `ParseOutcome`.** OTP, promo, reminder, offer, loan-ad and balance-only messages are `NonFinancial`: counted by (kind, rule id), never stored as rows. A financial-looking message that fails parsing becomes `Rejected` or `Unknown` with a reason, and a text-free `Skeleton` row is kept for template authoring.
- **Unknown direction** keeps its amount (`Direction.unknown`). Its ledger class is `NeedsReview`: it is excluded from totals and shown in the review queue, where the user resolves it.
- **Event identity:** an SMS is identified by its inbox `_id`, or by a keyed fingerprint within 120 s (the live and inbox copies carry different ids and timestamps). A notification is identified by its key **and** fingerprint. A notification key is never a reconciliation reference, because apps reuse keys.
- **Poison events:** an event that fails three times is dead-lettered as `Unknown(engineFault)` and acked, so it never blocks the queue or a cursor. A store-unavailable error aborts the run without counting. Five faults with no success also stop the run (a systemic fault).
- **Catch-up and backfill** stop at the first failure. The cursor only reaches the last contiguous success.
- **Templates** are per-bank JSON with a `rev`, plus required synthetic positive and negative fixtures. `TemplateBundle.load(previous:)` quarantines a template whose content changed without a rev bump. Every parse stores a `ParserStamp` (bundle version, template id and rev, engine rev). Generic catch-all templates are off by default.
- **Re-parse:** `ReparsePlanner` selects events with stale stamps. The `Reprocessor` re-reads them from the system SMS store by id, verifies the fingerprint, and re-runs `Settler`. Notifications and deleted SMS cannot be re-parsed (accepted, see `DECISIONS.md` #6).
- **Sender gate (built, #85):** a sender is a 2-letter header plus a 3-9 character code with an optional category letter, with or without hyphens (`VM-HDFCBK`, `VMHDFCBK`, `AD-HDFCBK-S`). A hyphenless header needs at least 6 characters after the 2 letters. The code is looked up in the bundle's bank map, then with one trailing letter removed. Numeric senders stay rejected. `IngestGate.kt` follows the bundle; gate fixtures cover both sides.
- **Generic fallback (built, #85):** runs only when no template matches and the sender is a known bank code or the body carries an account mask. It reads amount (not the balance), direction, account last 4, payee and reference. The result has template id `generic` and shows "unsure" until the user taps "Looks right" or fixes it. No direction gives `Direction.unknown`, so `needsReview`. A read from a sender that is not in the bank list (a biller, a fintech, a registrar, a shop) is stored as `needsReview` whatever its direction, so it is out of every total until "Looks right" promotes it to spend or income as it read; the bank's own SMS for the same payment (a shared reference) promotes it too. A bare 7+ digit "A/c No" number is not an account mask, and `VPA x@ybl` / `UPI ID x@okaxis` go to `upiId`, not the payee. The negative classifiers run first.
- **Safety checks (built, #88):** every template result needs an amount above zero and below ₹1 crore, not equal to the balance in the same message, and a direction verb that agrees with the template; otherwise it falls to the fallback. Templates from published formats are `verified: false` and parse as exact. Declined, "will be debited", mandate and statement messages are `NonFinancial`.
- **Companion SMS (built):** a template marked `companion: true` (a Canara "An amount of INR X has been DEBITED" with no reference and no payee) merges into the detailed event, see §7.
- **Rescan (built):** `needsRescan()` is true when the backfill finished under an older bundle version. `rescan(archive)` reads the inbox again without moving the backfill cursors. Stored messages are skipped, `unknown` and `rejected` skeletons that now parse are upgraded in place, no transaction id changes, and the version is stored in `Cursors` (`bundle_version`). The import screen says "Fincy learned new bank formats. Reading your past SMS again." The rescan adds to the shown "Checked N messages" count.
- **Account Aggregator** and manual facts skip the parser and enter through `ingestStructured`, followed by the same reconcile and classify steps.

## 7. Reconciliation (built for SMS; notifications planned)

`Reconciler.reconcile(ReconcileInput) → ReconcilePlan` is a pure function. On every change it re-derives the affected neighborhood (events linked by shared reference, by amount within a time window, or by refund/reversal probes) from the **set** of its events. It never attaches an event to a transaction at arrival time.

- **Strong match:** union-find over a shared UTR/RRN with the same amount and direction.
- **Probable match:** a deterministic 1:1 assignment between SMS and notification, within a window derived from each event's time precision: `min(2 min + a.uncertainty + b.uncertainty, 30 min)`. Two events from the same channel never merge on proximity alone.
- **Companion exception (built):** a companion-template event merges into another event of the same bank when the account digits are suffixes of each other (`773` and `2773`), amount and direction are equal and the times are within 10 minutes. The merge is 1:1: a companion joins only a row that has a detailed event and no companion, and a detailed event only a row that has a companion and no detailed one. The transaction keeps the detailed event's facts. This is the only proximity merge inside one channel.
- **Transfer pairing (built, #86):** `classifyAll` pairs a debit from an own account with a credit to another own account (same amount, within 30 minutes or sharing a UPI reference, closest in time, 1:1, reference first and a deterministic tie-break; credits are indexed by amount and sorted by time, so it is O(n log n)) and marks both `transfer`. It sits in the classification overlay, not in the reconciler, so a rescan or a late event re-derives it. Own accounts are `(bank, digit suffix)` seen in parsed SMS. Own-name payees and card-bill templates or payees are `transfer` too. A user decision wins.
- **Stage lattice** (pending → completed / failed → reversed); fields are merged by `SourcePrecedence` with per-field provenance; refunds and reversals are `TxnRelation` offsets.
- **Stable ids:** the oldest id wins and the loser is aliased, so decisions keyed on the old id carry over.
- **Required properties (property-tested):** idempotent; order-independent; no proximity merges within one channel; ids are monotone; offsets never become income; unknown direction merges only via a strong match. An unknown-direction event that strongly matches both a debit and a credit stays alone (`ambiguousStrongMatch`).
- All windows live in `MatchPolicy`.

## 8. Classification order (levels 1, 2, 4, 5 and 7 built as rules; the rest planned)

**User decisions outrank every level.** A per-transaction correction or an "always this category for this payee" pin is stored in `user_decisions` and wins through the `v_ledger` view. No re-parse or re-classification can overwrite it. The pin also feeds level 4.

1. Deterministic rules
2. Verified merchant identification
3. UPI ID → merchant mapping
4. User's own recipient history (P2P: ask → suggest → auto, derived from the user's outcomes, never stored as a mode)
5. Personal behavioural learning
6. Opt-in, privacy-preserving global merchant intelligence
7. Contextual classification
8. AI/ML fallback, only for unresolved cases

- **Built (smart ledger):** `user_decisions` holds per-transaction category, transfer override and "looks right". Level 1 is the template and keyword rules, level 2 the bundled merchant directory (strict matching: an `ambiguous` entry matches only exactly or with a business word, so a person is never read as a brand), level 4 the user's payee rules and confirmed P2P patterns, level 5 the behaviour patterns (`rides`, `regularPayee`, `recurring`, `foodDelivery`, `quickCommerce`, `dayParts`: suggested, confirmed, dismissed, off, insight), level 7 the category keywords. Level 3 (UPI ID mapping) has no data source yet. "Not a payment" (`user_decisions` kind `exclude`, `FincyEngine.setExcluded`) makes the effective class `needsReview`, not unsure and not counted in `MonthSummary.needsReview`; undo deletes the decision. `classifyAll` matches the merchant directory once per distinct payee and passes it to `findTransfers`; `recurring` and the other rule kinds group P2P payees only (a merchant's category comes from the merchant), and a pattern rule carries `payeeName` (the payee as written) to show. Precedence: user payment category, user payee rule, transfer, merchant, confirmed pattern (P2P spend only), keyword, `other`. No calibration table or `AutoApplyPolicy` yet: a pattern is applied only after the user confirms it.
- Levels 1-5 run inline during ingest. Levels 6-8 are deferred to an enrichment job.
- The level set is an exhaustive `switch`, so a missing level is a compile error.
- Levels return raw scores. A calibration table (a Beta posterior per bin, built from confirm/correct outcomes) turns those scores into stored confidence, and `AutoApplyPolicy` alone decides whether to apply, suggest or ask.
- Each result stores *why* it was chosen (provenance).

## 9. Data model (planned)

Every table has one writer. Derived tables can be rebuilt from the input tables plus `user_decisions`.

| State | Sole writer |
|---|---|
| `source_events`, `event_facts_rows`, `event_refs` (inputs, text-free) | ingest / reprocessor |
| `transactions`, `txn_events`, `txn_relations`, `txn_aliases` | Reconciler, via `LedgerWriter.apply(plan)` |
| `txn_classification`, `counterparties`, `counterparty_identifiers` | Classifier |
| `user_decisions`, custom `categories`, `calibration_bins` | DecisionService (authoritative) |
| `scan_cursors`, `ingest_stats`, `event_faults` | ingest pipeline |
| `scan_intents` (a QR the user scanned: payee, UPI ID, MCC, time; matched scans kept, unmatched deleted after 90 days; a payment matches by its own time, never by the SMS read time) | `FincyEngine` (insert on scan, no reclassify), `classifyAll` (match and retention) |
| `parser_state`, `template_revs` | `FincyEngine.open` |
| `consents` | Consents |
| `sync_outbox` | ledger apply + decisions (enqueue), SyncSource (drain) |

- **Built differently from the table above (engine foundation, 2026-12-05; approved, `DECISIONS.md` #37, #38):** facts and references are columns on `source_events`, not separate `event_facts_rows` / `event_refs` tables. The ledger is read from `transactions` directly until `v_ledger` exists, because it needs classifications and decisions first. Built tables: `source_events`, `transactions`, `txn_events`, `ingest_stats`, `cursors`, `budgets`, `category_rules`, and (schema v4) `txn_classification` (one writer: `classifyAll`), `user_decisions` (the user's per-transaction decisions) and `pattern_candidates` (one writer: `classifyAll`; a pattern's status is the user's decision).
- `v_ledger` merges transaction, classification and user decision, and states the precedence once, in SQL. UI, sync and export read only `v_ledger`.
- Staleness is derived (`based_on_rev < rev`), never stored as a flag.
- `recipient_profiles` is a view (`v_recipient_stats`). Parser versions are `ParserStamp` columns plus `template_revs`.
- Export and erase are driven by `DataLifecycle.registry`. A test fails when a table has no policy.
- Money is **integer paise** (`Paise`), never floating point. The signed `LedgerDelta` comes only from `ledgerEffectOf(LedgerClass)`.
- Timestamps are stored in UTC (`Instant`). Printed bank times become IST in exactly one function. Day bucketing happens at query time.
- Every schema change needs a Drift migration and a test that upgrades from the previous version.

## 10. Privacy enforcement (planned)

| Leak path | What blocks it |
|---|---|
| Logging raw text | `Log.event(LogEvent, {LogField: LogValue})` accepts no String values. Kotlin `FLog` has the same shape. `print` and `android.util.Log` fail architecture tests. |
| Kotlin `toString` | Types that hold text are not `data class`. Pigeon DTOs are built only in `ContractHost.kt`. |
| Dart Pigeon `toString` | The generated Dart `InboxSmsMsg` is a plain class whose `toString` also prints the body. Never log, interpolate or `print` it or an `InboxPageMsg`; `AndroidBridge` converts it to `IncomingSms` (`RawText`) at once and `SmsReadFailure` carries only a code. |
| Exception text | `tryParse` and sealed results. Faults are enums only. `Parser.parse` never throws (fuzz test). |
| Storing raw text | No column can hold it. `RawText` has no `toJson`, and its `toString` shows only the length. Nothing after identity (fingerprint) and `Parser.parse` stores or logs it. `Skeleton` and `CounterpartyName` have closed construction. |
| Storing OTPs or non-financial messages | `NonFinancial` writes no row. The native gate drops credential shapes before disk. **Accepted exception:** an OTP that carries an amount and evades the shapes may sit AES-GCM-encrypted in the native queue for up to 72 h, deleted on ack. Dart drops it without writing a row. |
| Upload | `SyncEnvelope` has no field that can carry message text. The payload is projected at send time under the current consent scope. |
| Revoked consent | Components are disabled, the queue is purged, and the engine refuses events one by one. |
| Brute-forcing hashes | Keyed HMAC only. Cohort HMAC plus server-side k-anonymity for anything shared. |

## 11. Backend (milestone 2 built, pending merge)

Security, sign-in, payments and premium entitlements follow `SECURITY.md` (#51, #52).

- Node, Express 5, TypeScript (ESM), zod for validation. PostgreSQL by default, MongoDB only for a module that clearly needs document storage (`DECISIONS.md` #27). MikroORM for both, including migrations (#28). The job queue is pg-boss on PostgreSQL (milestone 2; it replaces Celery from the earlier FastAPI plan). Redis is not used yet. Docker Compose for local development.
- Layout (built): `backend/src/server.ts` (entrypoint), `src/app.ts` (`createApp`: middleware, routes, error handlers), `src/config.ts` (env, zod), `src/http/` (shared HTTP pieces), `src/modules/<name>/` (one folder per module), `test/` (Vitest + Supertest).
- A **modular monolith**: no microservices until there is a proven need.
- Responsibilities: auth, multi-device sync, backup, consent records, global merchant intelligence (opt-in), audit logs, export and deletion.
- **What crosses the wire** (`packages/fincy_engine/lib/src/sync/wire.dart`):
  - `SyncTransactionV1`: device-minted id, amount, direction, time, bank and last 4 digits, category, ledger class, stage, and the counterparty name only under the wider `SyncScope`.
  - Tombstones.
  - The opt-in `GlobalIntelContribution`: a cohort-HMAC identifier plus a category, with no amounts, times or ids.
  - Source events, skeletons and raw text never cross.
- Environment-based config through dotenvx (#79). `backend/.env` (dev) and `backend/.env.production` are committed encrypted; `npm run dev` and `npm start` run through `dotenvx run -f .env[.production] --`, which reads `DOTENV_PRIVATE_KEY[_PRODUCTION]` from the environment or the git-ignored `backend/.env.keys`. `npm test` does not use dotenvx (defaults and `TEST_DATABASE_ADMIN_URL`). `mobile/.env[.production]` holds the app config (`FINCY_API_URL`, `FINCY_ENTITLEMENT_PUBLIC_KEY`, base64 Firebase files); `mobile/tool/with_env.sh [dev|production] <flutter args>` decrypts it, writes the git-ignored Firebase files and passes `--dart-define`. `tool/check-env-encrypted.sh` (root `npm run check:env`, CI) rejects plaintext in committed env files. Optional `FIREBASE_SERVICE_ACCOUNT_JSON` (JSON content) gives firebase-admin credentials for user deletion.

**Milestone 2 (built 2026-12-06 on `feat/app-milestone-2`, pending final review and merge; decided 2026-12-06, #77, #78).** Spec `superpowers/specs/2026-12-06-app-milestone-2-real-services-design.md`, plan `superpowers/plans/2026-12-06-app-milestone-2-real-services.md`.

- Built (module list and migrations are in the §2 Backend row): `src/db` (MikroORM, PostgreSQL, migrations), `src/http` (`/v1` router, zod DTOs, correlation id), `src/jobs` (pg-boss), and under `src/modules/`: `auth` (also serves `/v1/me`; `SECURITY.md` §6), `users`, `billing` (`SECURITY.md` §4), `splits` (with groups and invites), `referrals`, `registry` (upi hash stored as HMAC with a server-only `REGISTRY_PEPPER`; `SECURITY.md` §7), `wiring.ts`.
- Rate limiting on PostgreSQL (`rate-limiter-flexible`, built). Redis is deferred until deployment.
- Docker Compose runs PostgreSQL for local development and tests; CI uses a service container (built).
- Split members on the server are Fincy users only. A non-user member and their number stay on the inviting user's device until the person joins (§13 item 13 resolved per the spec; the DPDP legal check still applies before shipping).
- API contract (v1): the full table is in the plan under "API contract". Groups: `/v1/auth/*` (firebase, truecaller, refresh, logout), `/v1/me` (GET, PATCH, DELETE, `/registry-opt-in`), `/v1/entitlements` (+ `/token`), `/v1/purchases/google|apple`, `/v1/webhooks/google-rtdn|apple`, `/v1/auth/logout-all`, `/v1/groups` (+ `/:id/invites`, `/join`), `/v1/splits` (+ `/ticket`), `/v1/balances`, `/v1/settlements`, `/v1/referrals/me`, `/v1/registry/votes` and `/v1/registry/:upiHash`. All need `Authorization: Bearer <access>` except auth refresh/sign-in and webhooks.

**App auth flow (built, milestone 2, branch ms2/b5).** `startApp` builds a `ProviderContainer` and the router with `AuthRouting`. `initialAuthState` (`lib/app/auth/initial_auth.dart`) reads the stored session, the onboarded flag, the stored onboarding step and the app-lock flag: no session is `SignedOut` (the local ledger is untouched); a session without a finished first run resumes at its step; the lock, when on, gives `Locked`; else `Ready`. Sign-in (`lib/features/auth/`) goes through the `SignInService` seam: Truecaller one-tap (Android), phone number with Firebase OTP, Google, Apple (iPhone). The Firebase ID token, or the Truecaller authorization code with its PKCE verifier, goes to `ApiClient.authenticate` (`/v1/auth/firebase` or `/v1/auth/truecaller`). Firebase starts lazily; missing config reads as "not available on this build". The first run (`lib/features/onboarding/`) is name, swipes, SMS disclosure (Android), Shortcuts (iPhone), notifications, import (Android), moved by `OnboardingFlow.advance`; the router follows the auth state so each step is one screen. The app lock (`lib/features/lock/`) uses `local_auth` through `DeviceAuthenticator`; it is optional and off by default (`appLockProvider`), applies on a cold start, after a sign-in and after 60 s in the background (or a clock set back), and is not asserted over a flow that sets `lockSuspendedProvider` (export, delete). A phone that can no longer check (no screen lock) keeps a locked app locked. Raw SDK calls sit in `lib/app/platform_services.dart` (excluded from the coverage gate); error mapping and unlock decisions are in covered files. New packages: firebase_core, firebase_auth, google_sign_in, sign_in_with_apple, local_auth, truecaller_sdk, permission_handler, sms_autofill, crypto. Owner-provided config: `SIGN_IN_SETUP.md`. **Final-review fixes (2026-12-06):** the user's own sign-out warns, then wipes the ledger, budgets, rules, pending people, entitlement cache and the first-run flag, and signs the Firebase and Google SDKs out (a forced sign-out ends only the SDK sessions and keeps data); a new account (`isNew`) always starts the first-run steps. The in-app re-verify for account delete asks the user to type their number (`/v1/me` returns it masked) and signs Firebase out afterwards. An optional invite code on the sign-in screen is sent as `referralCode`. Settle up is a manual record only (#93): the user marks a settlement they made themselves. Fincy opens no UPI app, so there is no "Pay via UPI", no UPI ID field, no "Did you pay?" prompt and no `pending_settle` store, and `lockSuspendedProvider` is removed. The paywall buys the Play base plan, or the free-trial offer when Play lists one, and shows the base plan's recurring price.

**Backend additions after review (2026-12-06):** migration `20261206006000_fk_indexes` adds indexes on foreign keys (declared in the entity schemas, drift guard green); `20261206007000` adds `referral_redemptions.referee_hash`. Creating an invite purges invites expired or revoked more than 30 days ago. Joining re-reads the invite under the lock, so a join racing a revoke, an expiry or a group delete answers 404 `invite_invalid`, and an invite for a group deleted meanwhile answers 404 `not_found`. The entitlement token claim is `dev` (device id). `TRUST_PROXY_HOPS` must be set in production.

**Not built yet (milestone 2 leaves these out on purpose):**
- Deployment (AWS Mumbai when deployed) and Redis.
- Live SMS receiver, `PendingQueue`, drain workers and notification listener (§4); iOS Shortcuts App Intent (`IOS_INGESTION.md`).
- Push delivery of security notices (new-device sign-in notice for the previous device): the server records `security_events`, but no push channel exists.
- Inbox persistence: the in-app inbox is in memory and is lost on restart.
- Savings goals (the engine has no goal API); statement import, export and notification settings are info placeholders.
- Invite deep links: group codes are typed in by hand (the invite and join screens are built).
- Multi-device sync, backup and a real classifier.

## 12. Future: Account Aggregator

AA becomes another source that skips parsing: an adapter maps AA data to `StructuredEvent` and calls `ingestStructured`. AA outranks SMS in `SourcePrecedence` and clusters with SMS by UTR, with no reconciler change. It needs an eligible FIU partner and is not an MVP dependency.

## 13. Open questions

1. ~~SQLCipher for the ledger in Phase 0?~~ Decided: encrypted from the first build with SQLite3MultipleCiphers (#56).
2. Ship `HEADLESS_DRAIN_ENABLED=false` until the Xiaomi/Oppo/Vivo/Samsung device matrix passes?
3. Do target banks send alerts over RCS (which never fires `SMS_RECEIVED`)? Measure on real devices early.
4. The window values need tuning against real-device corpora (kept out of the repo): identity 120 s; cross-channel window base 2 min, capped at 30 min; lifecycle chain 30 min; offset lookback 45 days; poison threshold 3; systemic limit 5.
5. Generic templates for specific banks (at prior confidence, flagged)?
6. ~~A misfiring non-financial rule can't be undone by re-parse. Should a classifier-rule bundle bump trigger a bounded inbox rescan?~~ Answered (#85, 2026-12-07): yes. A bundle version rise triggers one rescan of the inbox (§6); stored messages are skipped and `unknown` and `rejected` skeletons that now parse are upgraded.
7. Pending as provisional in totals? Keep `balanceAfter` under "minimal fields"? Count notification-only payments by default (flagged)?
8. Bundle signing (key custody, rotation, rollback) once bundles are downloadable. Phase 0 ships bundled assets only.
9. Drift executor support for `BEGIN IMMEDIATE`. Test two engines on one WAL file on a device.
10. Per-event write-unit throughput on a 10k-message backfill on a low-end device.
11. Dual-SIM and multipart reassembly. iOS has no SMS source, so it relies on notifications, email or AA.
12. Should the counterparty name sync by default, or only under `SyncScope.counterpartyNames`?
13. Shared expenses and splitting (`DECISIONS.md` #17, #21, #22) are not in the Phase 0 design: data model, split inference, prompt surfaces, syncing groups between users, and settle-up (a manual record only since #93; the UPI intent was dropped). A non-user is identified by phone number (#25). Storing that number on the backend is personal data the non-user never consented to, so it needs a DPDP Act check. Resolved for milestone 2 per the spec (2026-12-06): non-user members and their numbers stay only on the inviting user's device and sync after the person joins; the server holds Fincy users only. The legal check stays open before splits ship. Fallback (#25): people must join first.
14. The UPI ID category registry (`DECISIONS.md` #16, #20) extends level 6 to P2P UPI IDs. It shares only an allowlist of general categories and returns top-5 percentages per UPI ID. Percentages are shown only once at least 5 distinct users have categorised the UPI ID (#24); the server must enforce this, not the app.
15. Investment tracking (`DECISIONS.md` #19): sources and data model are not designed.
16. iOS ingestion (`DECISIONS.md` #30, #31): feasibility checked on 2026-12-05, see `IOS_INGESTION.md`. A Shortcuts Message automation calls an App Intent that gates and queues the text; Dart drains the queue on the next app open. Still to design: the iOS queue and Pigeon calls, the trigger keyword set, setup and "automation went silent" UX, bank statement import (format, on-device parsing), and an App Store review check.

## 14. Decision log

The decision log lives in [`DECISIONS.md`](DECISIONS.md). Record every significant decision there, and update this document when a decision changes the design.
