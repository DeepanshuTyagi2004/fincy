# Fincy — Security rules

The security rules for the app, the backend and payments. Read this before you touch payments, premium features, sign-in, the backend API, storage, networking, or release builds.

Status: written 2026-12-06 from decisions #51 and #52. Payments and premium are not built yet; this document is the design they must follow. Rules marked **MUST** are binding; **SHOULD** needs a written reason in the PR to skip. External facts (store APIs, Indian law) were checked on 2026-12-06; re-check the ones marked *(re-check)* before launch.

Related: privacy rules in `ARCHITECTURE.md` §10, Play rules in `GOOGLE_PLAY_COMPLIANCE.md`, traps in `COMMON_FOOTSHOTS.md`, checks in `REVIEW_CHECKLIST.md`.

## 1. Threat model

**What we protect**

| Asset | Where it lives | Worst case |
|---|---|---|
| SMS-derived financial data | Phone (ledger), synced fields on the backend | Leak of a user's spending history |
| Credentials and OTPs | Never stored (dropped by the native gate) | Account takeover elsewhere |
| User accounts and sessions | Backend | Takeover of a Fincy account and its synced data |
| Paid entitlements | Backend (source of truth) | Premium used without paying; revenue loss |
| Store and signing keys | Secret manager, Play/App Store consoles | Fake purchases, malicious app updates |
| Shared UPI registry | Backend | Poisoned category suggestions for everyone |

**Who attacks**

- **Modders:** decompile, patch and repackage the APK to unlock premium or remove checks. Assume they read all client code.
- **Account attackers:** credential stuffing, OTP brute force, SIM swap, stolen refresh tokens.
- **API abusers:** call our API directly with a scripted client; replay purchases; use another user's ids.
- **Network attackers:** hostile Wi-Fi, user-installed CA certificates, TLS interception.
- **Device-level threats:** lost or shared phones, malware with accessibility or overlay powers, rooted or jailbroken devices.
- **Insiders and supply chain:** a leaked server key, a malicious npm or pub package, a compromised CI secret.

**Starting assumption:** the client is untrusted. Anything the app decides on its own can be faked. Anything the backend decides, using data the store or Google/Apple sign, cannot.

## 2. Principles

1. **The backend decides money and access.** Purchases, entitlements, refunds and premium access are decided on the backend only (#51). The app shows what the backend says.
2. **Privacy first stays first.** Security features must not move raw SMS or credentials off the phone (`ARCHITECTURE.md` §10). Integrity checks send verdicts, not content.
3. **Defence in depth, no single lock.** Integrity attestation, obfuscation, tamper checks and server rules each fail sometimes; together they make cracking expensive (#52).
4. **Fail closed for paid things, fail open for the user's own data.** A failed integrity check can withhold premium; it must never lock users out of their own ledger, export or delete.
5. **Least privilege everywhere:** API scopes, database roles, service accounts, app permissions, team access.
6. **Every rule has a test or a check.** A rule nobody can verify is a wish (`CODING_RULES.md` §4).

## 3. Payments and premium: high-level design (HLD)

### 3.1 Scope

"Payments" here means users buying Fincy premium. Fincy still never makes, routes or touches money transfers (`PROJECT_OVERVIEW.md`); settle-up keeps opening the user's UPI app.

- **Android:** Google Play Billing. Play policy requires Play Billing for in-app digital features and subscriptions. India also allows user choice billing (an alternative billing system next to Play, with a 4% lower service fee); that is a business decision for later and follows the same backend rules.
- **iOS:** StoreKit 2 with the App Store Server API.
- **Products:** subscriptions (monthly/annual) and possibly one-time unlocks. Pricing is not decided.

### 3.2 Components

```
 Phone (Flutter)                          Fincy backend (Node, PostgreSQL)                     Stores
 ───────────────                          ──────────────────────────────────                    ──────
 Paywall UI ── buy ──► Play Billing / StoreKit 2 ────────────────────────────────────────────► Google Play / App Store
     │                    │ purchaseToken / signed transaction
     │                    ▼
     │            POST /v1/purchases/{google|apple} ──► Purchase verifier ── server-to-server ─► Play Developer API /
     │                                                    │                                    App Store Server API
     │                                                    ▼
     │                                              Entitlement service ◄── store notifications ◄─ RTDN (Pub/Sub push) /
     │                                                    │   (renew, cancel, refund, revoke)       App Store Server Notifications V2
     │                                                    ▼
     │            GET /v1/entitlements ◄──────────── entitlements table (source of truth)
     │            POST /v1/entitlements/token ◄──── Integrity gate (Play Integrity / App Attest) + token signer
     ▼
 Premium features: server-backed (API checks entitlement on every call)
                   on-phone extras (need a valid signed entitlement token)
```

### 3.3 Flows

1. **Purchase.** The app starts the store purchase with an account link: Android `setObfuscatedAccountId` = HMAC of the Fincy user id (never the raw id or any personal data); iOS `appAccountToken` = a UUID the backend minted for that user. The app sends the result (Android `purchaseToken`, iOS signed transaction) to the backend. The backend verifies it with Google or Apple server to server, checks the account link matches the signed-in user, writes the entitlement, then acknowledges (Android) and answers. The app unlocks only when the backend says so.
2. **Restore and new devices.** The app sends the store's current purchases to the same endpoint; the backend re-verifies and links them to the signed-in account. One purchase belongs to one Fincy account.
3. **Renewals, cancellations, grace periods, refunds and chargebacks** arrive as store notifications to the backend. The backend re-reads the full state from the store API (notifications carry only an id), updates the entitlement and records an event. A daily reconcile job re-checks every non-expired subscription, in case a notification was lost.
4. **Premium checks.** Server-backed features check the entitlement on every request. On-phone extras use a short-lived signed entitlement token (§5).

## 4. Payments and premium: detailed design (LLD)

### 4.1 Data model (PostgreSQL)

| Table | Key columns | Notes |
|---|---|---|
| `store_purchases` | `id`, `user_id`, `platform` (`google`/`apple`), `store_purchase_id` (Google `purchaseToken`, Apple `originalTransactionId`), `product_id`, `account_link` (HMAC / `appAccountToken`), `state`, `expires_at`, `acknowledged_at`, `linked_purchase_id`, `environment` (`production`/`sandbox`), `raw_last_verified` (jsonb), timestamps | Unique on `(platform, store_purchase_id)`. **MUST NOT** key on Google `orderId` (promo purchases have none). |
| `entitlements` | `user_id`, `entitlement` (e.g. `premium`), `source_purchase_id`, `state`, `valid_until`, `updated_at` | One row per user and entitlement. The only table any feature check reads. |
| `store_notifications` | `id`, `platform`, `message_id` (unique), `received_at`, `signed_payload` (raw, as received), `processed_at`, `outcome` | Dedup on `message_id`; keep the raw signed payload for audits and replays. |
| `entitlement_events` | `id`, `user_id`, `purchase_id`, `from_state`, `to_state`, `reason`, `actor` (`verify`/`notification`/`reconcile`/`support`), `at` | Append-only (no UPDATE or DELETE grant for the app role). |
| `integrity_verdicts` | `id`, `user_id`, `device_id`, `platform`, `verdict_summary` (jsonb), `decision`, `at` | Verdicts only; no device identifiers beyond our own `device_id`. Kept 90 days. |
| `devices` | `id`, `user_id`, `platform`, `attest_key_id` (iOS App Attest), `device_public_key` (for token binding), `first_seen`, `last_seen`, `revoked_at` | One row per installed app instance. |

Money in these tables (prices, if ever stored) is integer minor units plus currency code, as everywhere else (`CODING_RULES.md`).

### 4.2 Entitlement states

```
pending ─► active ─► grace ─► on_hold ─► expired
             │   ▲      │         │
             │   └──────┴─────────┘ (recovered)
             ├─► canceled (still valid until expires_at) ─► expired
             ├─► paused ─► active
             └─► revoked (refund, chargeback, fraud) — ends access at once
```

- Access is granted in `active`, `grace` and `canceled` (until `expires_at`). Not in `pending`, `on_hold`, `paused`, `expired` or `revoked`.
- Map store states explicitly: Google `subscriptionState` (`ACTIVE`, `IN_GRACE_PERIOD`, `ON_HOLD`, `PAUSED`, `CANCELED`, `EXPIRED`, `PENDING`, `PENDING_PURCHASE_CANCELED`) and Apple subscription statuses. An unknown value maps to "no access" and raises an alert.

### 4.3 API (all under `/v1`, JSON, zod-validated)

| Endpoint | Auth | What it does |
|---|---|---|
| `POST /purchases/google` | User access token | Body: `purchaseToken`, `productId`. Verify with `purchases.subscriptionsv2.get` (or `productsv2` for one-time), check `obfuscatedExternalAccountId` matches the user, check state is purchased (never grant `PENDING`), handle `linkedPurchaseToken` (revoke the old token's entitlement), write entitlement, then acknowledge. Idempotent on the token. |
| `POST /purchases/apple` | User access token | Body: signed transaction (JWS). Verify the signature chain to Apple's root with Apple's `@apple/app-store-server-library`, check bundle id, environment and `appAccountToken`, confirm with the App Store Server API (`api.storekit.apple.com`), write entitlement. Idempotent on `originalTransactionId`. |
| `GET /entitlements` | User access token | The user's current entitlements and `valid_until`. Never cached longer than 5 minutes by the app for server-backed features. |
| `POST /entitlements/token` | User access token + integrity proof | Issues the on-phone entitlement token (§5) after the integrity gate. |
| `POST /webhooks/google-rtdn` | Pub/Sub push with an OIDC token | Verify the push JWT (issuer Google, audience = our endpoint, the configured service account), dedupe on `messageId`, then re-read state from the Developer API. Answer `pendingRefundReviewNotification` (chargeback review) within 24 hours via `Orders.reviewRefund`. |
| `POST /webhooks/apple` | Signed payload | Verify the JWS `x5c` chain to Apple's root CA and the bundle id, dedupe on `notificationUUID`, then update from the decoded transaction. Handles `REFUND`, `REFUND_REVERSED`, `CONSUMPTION_REQUEST`, renewals and expiries. |

Rules for this API:

- **MUST** acknowledge Google purchases within 3 days of purchase, or Google refunds them automatically. Acknowledge right after granting; a failed acknowledgement is retried by a job and alerts after 24 hours.
- **MUST NOT** trust any price, product, expiry or state sent by the app. Only the store's server answer counts.
- **MUST** reject a purchase whose account link belongs to another user (log it as possible sharing or fraud). If our fraud checks fail, do not acknowledge; revoke with `purchases.subscriptionsv2.revoke` or `Orders.refund`.
- **MUST** process webhooks idempotently and in any order: always re-read the current state from the store before changing the entitlement.
- **MUST** answer webhooks fast (enqueue, then process in a job) and return non-2xx on failure so the store retries.
- Sandbox and production purchases **MUST** never mix: production rejects sandbox receipts.
- Rate limits: purchase endpoints 10 requests per minute per user, webhooks unlimited but authenticated.

### 4.4 Keys and secrets for payments

- Google: a dedicated service account with only the Play Developer API permission it needs (view financial data, manage orders) and a separate one for Play Integrity decoding.
- Apple: the In-App Purchase key (`.p8`), key id and issuer id; App Store Connect notification URLs per environment.
- All stored in the secret manager, never in the repo or app (`COMMON_FOOTSHOTS.md`). Rotated yearly and on any staff change.

### 4.5 Tests

- Unit: state mapping for every store state and notification type; idempotency (same token twice, same notification twice, out of order); account-link mismatch; `linkedPurchaseToken` revocation; unknown state → no access.
- Integration: Play license testers and test cards; App Store sandbox and StoreKit test configuration; a recorded set of signed notifications replayed through the webhook.
- A test that no endpoint grants access from client-supplied fields.

## 5. Premium protection against modded apps (#52)

### 5.1 The two kinds of premium

| Kind | Examples (illustrative, not decided) | Protection | Can a mod unlock it? |
|---|---|---|---|
| **Server-backed** (main value) | Multi-device sync and backup, shared split groups with sync, server-computed insights over synced data, registry-powered suggestions | The backend checks `entitlements` on every request | No. Without a verified purchase the server refuses. |
| **On-phone extras** | Extra themes, advanced local charts, local export formats | Signed entitlement token + integrity + obfuscation + tamper signals | Possible with effort; accepted residual risk (#52). |

Rule: when a premium feature can reasonably use the server, it **SHOULD** be server-backed. A feature that sends extra data to the server for this reason still follows the privacy rules: only synced fields, never raw SMS.

### 5.2 Entitlement token (on-phone extras)

- **Format:** compact JWS signed with Ed25519 (`EdDSA`). Claims: `sub` (user id), `dev` (device id), `ent` (entitlements), `iat`, `exp`, `ver` (key version). Lifetime **24 hours**; the app refreshes it when online and keeps a **72-hour offline grace** from `exp`, then locks extras until it reconnects.
- **Issued only when:** the entitlement is active, the session is valid, and the integrity gate passes (§5.3). The signing key lives only on the backend (secret manager / KMS); the app ships the public keys, current and next, for rotation.
- **Device binding:** at first run the app creates a non-exportable key pair in Android Keystore or the iOS Secure Enclave and registers the public key (`devices.device_public_key`). The token names that device; requests for a token are signed with the device key, so a token copied to another phone is useless.
- **Checks in the app:** signature, `exp`, `dev` = this device, `ver` known. The check **SHOULD** run in several places (feature entry, render path, scheduled re-check), not one `isPremium` flag a patch can flip.

### 5.3 Integrity gate

**Android: Play Integrity API (standard requests)**

- Warm up once per app start; request a token with `requestHash` = SHA-256 of the request we are protecting (never the plain request).
- Decode **on the backend only** with `decodeIntegrityToken` (Google's servers). Check `requestDetails` (package, hash, timestamp within 5 minutes).
- To issue an entitlement token: `appRecognitionVerdict = PLAY_RECOGNIZED`, `appLicensingVerdict = LICENSED`, `deviceRecognitionVerdict` contains `MEETS_DEVICE_INTEGRITY`. Optional signals (`appAccessRiskVerdict`, `playProtectVerdict`, `recentDeviceActivity`) raise risk scores; they do not block on their own.
- Quota: 10,000 requests per day per Cloud project by default. Link the Cloud project in Play Console and request more before launch; cache a passing verdict per device for 24 hours.

**iOS: App Attest**

- Generate one App Attest key per user per device; attest it once against a server challenge; validate on the backend exactly as Apple documents (certificate chain to the App Attest root, nonce, `rpIdHash`, counter, `aaguid` for production). Bind the key to the user and reject a key already bound to someone else.
- Sign entitlement-token requests and other sensitive requests with assertions; check the counter strictly increases.
- If App Attest is unsupported, treat the device as unattested: server-backed premium still works; on-phone extras follow the server policy for unattested devices (default: allowed, with stricter server-side anomaly limits).

**On failure:** no entitlement token, so on-phone extras stay locked. Free features, the user's own data, export and delete keep working (principle 4). The app shows a plain message ("Premium features need the version of Fincy from the Play Store"), never a crash or a silent wipe.

### 5.4 Hardening the app (raises the cost; not a lock)

- **MUST:** release builds use `flutter build --obfuscate --split-debug-info=<dir>` (keep the symbols per build in CI artifacts, never in the repo) and R8 for the Android side (`isMinifyEnabled`, `isShrinkResources`); upload the R8 mapping to Play Console.
- **MUST:** `debuggable=false`, no test or debug endpoints in release, no secrets in the app (Flutter obfuscation does not hide strings).
- **SHOULD:** a runtime protection library (for example freeRASP) that detects root or jailbreak, hooking frameworks (Frida, LSPosed), emulators, repackaging and debuggers. Its results are **signals sent to the backend**, which decides; the app does not act alone on them (a modder removes local reactions first).
- **Server-side detection:** alerts when one purchase is linked to many devices, a device rotates App Attest keys, integrity failures spike for one app version, or requests arrive with impossible patterns.

## 6. Identity, sign-in and sessions

Sign-in is decided (#63, #64, #77, #78; milestone 2, in progress, decided 2026-12-06):

- Firebase Auth verifies phone OTP, Google and Apple sign-in. Firebase enforces the OTP attempt and send limits. The backend verifies the Firebase ID token (`POST /v1/auth/firebase`) and issues its own session; the Firebase token is not the session.
- Truecaller one-tap is a separate SDK. The backend verifies its authorization code server-side (`POST /v1/auth/truecaller`).
- The backend rate-limits `/v1/auth/*` (per IP, per device and per number), backed by PostgreSQL.
- A sign-in from a new device for an existing number re-verifies the number and notifies the previous device (SIM-change care).
- Hosting is AWS Mumbai (ap-south-1) when deployed. Deployment is out of scope for milestone 2. Items marked *(re-check)* stay marked.

Session rules:

- **MUST:** short-lived access tokens (15 minutes, Ed25519 JWT) and rotating refresh tokens (30 days, single use, bound to the device key). Reuse of an old refresh token revokes the whole session family.
- **MUST:** tokens stored only in Android Keystore-backed storage or the iOS Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), never in shared preferences or plain files.
- **MUST:** sign-out revokes the refresh token on the server; "sign out of all devices" exists; deleting the account revokes everything.
- **MUST:** phone OTP: 6 digits, 5-minute expiry, at most 5 attempts per code, rate limits per number, per device and per IP, and OTP sends capped per day. Firebase Auth enforces the OTP limits; confirm its settings meet these values.
- **SHOULD:** step-up checks (fresh sign-in or biometric) before export, account deletion, adding a device and changing the phone number.
- **SHOULD:** an optional app lock (biometric or device PIN) on opening Fincy.
- Passwords, if ever used: Argon2id, breached-password check, no length cap below 64.

## 7. Backend and API rules

Based on OWASP API Security Top 10 (2023) and ASVS 5.0.

- **Object-level authorisation (API1):** every query is scoped by the authenticated `user_id` in the data layer, not by ids from the request. A test per endpoint proves user A cannot read or change user B's rows.
- **Property-level authorisation (API3):** request schemas (zod) are strict (`.strict()`), so unknown fields are rejected; responses are built from explicit DTOs, never raw ORM entities.
- **Input:** zod at every boundary (already the rule); body size limit (100 KB default); no raw SQL with string building (MikroORM parameters only).
- **Resource limits (API4):** rate limits per IP, user and device (Redis); stricter on sign-in, OTP, purchases and exports; pagination with a max page size.
- **Errors:** generic messages; never return or log `err.message` from parsers (`COMMON_FOOTSHOTS.md`); correlation id in every response.
- **Transport:** TLS 1.2+ only, HSTS, no HTTP listener in production; CORS disabled (mobile clients only); security headers via helmet.
- **Webhooks and server-to-server:** authenticate every inbound call (OIDC for Pub/Sub, signed JWS for Apple); allowlist outbound hosts (Google and Apple APIs) to limit SSRF (API7).
- **Database:** separate roles for migrations and the app; the app role has no DDL and no DELETE on audit tables; encryption at rest on the managed database and backups; backups tested by a restore every quarter.
- **Secrets:** secret manager only; env vars injected at runtime; no secrets in logs, errors or client responses.
- **Logs:** structured; no SMS text, OTPs, tokens, full account numbers or purchase tokens (log a hash). Keep security-relevant logs for 180 days (CERT-In) and at least one year where DPDP Rule 6 applies *(re-check)*.
- **Clocks:** servers sync to NTP sources traceable to NIC or NPL (CERT-In).
- **Hosting region:** an India region by default, which keeps CERT-In log access simple *(re-check the residency wording before launch)*.
- **Supply chain:** lockfiles committed; Dependabot (or similar) and `npm audit` in CI; new dependencies reviewed for maintainer, licence, install scripts and data collection; no unpinned GitHub Actions (pin to commit SHA).

## 8. App rules (OWASP MASVS)

| MASVS group | Fincy rule |
|---|---|
| STORAGE | Ledger encrypted with SQLite3MultipleCiphers, key in Android Keystore / iOS Keychain (#56). Tokens only in Keystore/Keychain. Backups: exclude the database and tokens from cloud and device-transfer backups unless encrypted with a user key. Android: `allowBackup=false`. iOS: the ledger and its side files are marked `isExcludedFromBackup` through the `excludeFromBackup` contract method (#60). Secure storage never self-wipes (`resetOnError` off). |
| CRYPTO | Platform crypto only (Keystore, Secure Enclave, `package:cryptography` / `crypto`). No home-made crypto. Keyed HMAC for any hashed identifier (already the rule). |
| AUTH | §6. Biometric unlock uses the platform API with a Keystore/Keychain-bound key, not a boolean. |
| NETWORK | HTTPS only; `cleartextTrafficPermitted=false`; certificate pinning to our API with SPKI pins: the current key plus at least two backups, with an expiry date and a remote kill switch. Pin in Dart (`SecurityContext` / `badCertificateCallback` checks), because Android's Network Security Config does not cover Dart's `HttpClient` *(verify on a test build)*. Store APIs (Google, Apple) are not pinned. |
| PLATFORM | Only needed components exported; deep links verified (Android App Links, iOS Universal Links) and treated as untrusted input; `FLAG_SECURE` / screenshot-blocking on screens showing full account details or export codes; WebViews avoided (JavaScript off if ever used). |
| CODE | Release hardening (§5.4); minimum OS versions kept current; third-party SDKs vetted (none may see SMS-derived data, `GOOGLE_PLAY_COMPLIANCE.md`). |
| RESILIENCE | Play Integrity, App Attest, runtime protection signals (§5.3–5.4). |
| PRIVACY | `ARCHITECTURE.md` §10 rules stay in force; integrity and security signals carry no message content. |

## 9. Data protection and Indian law

- **DPDP Act 2023 and DPDP Rules 2025:** the rules were notified on 2025-11-13. Most duties (notice, consent, security safeguards, breach reporting, user rights, erasure) apply from **2027-05-13** *(re-check: MeitY has discussed shortening timelines)*. Fincy must have, before launch: a clear consent notice per purpose; erasure when consent is withdrawn or the purpose ends; reasonable security safeguards (encryption, access control, monitoring, backups); and breach notices to affected users and the Data Protection Board without delay, with a detailed report to the Board within 72 hours.
- **CERT-In directions (2022):** report listed cyber incidents to CERT-In within 6 hours of noticing them; keep ICT logs for 180 days; sync clocks to NIC/NPL time; name a point of contact.
- **Play Data safety and Apple privacy labels** declare the security practices: encryption in transit, deletion on request, and what syncs.
- Non-users' phone numbers for splits still wait for the legal check (#25, #43).

## 10. Operations

- **Incident response:** one runbook covering who decides, how to revoke keys and sessions, how to force an app update, and how to notify users, the Data Protection Board (72 hours) and CERT-In (6 hours). Rehearse it before launch.
- **Key rotation:** entitlement signing keys yearly (the app ships current and next); store API keys yearly and on staff change; pinning keys planned with backups in place first.
- **Monitoring:** alerts for webhook failures, unacknowledged Google purchases older than 24 hours, integrity-failure spikes, sign-in and OTP abuse, and 5xx rates on payment endpoints.
- **Before launch:** an external penetration test of the app and API, a MASVS-L2 self-assessment for payments and auth, and a privacy review.
- **After launch:** a security contact (`security.txt` on the website), then a bug bounty once revenue justifies it.

## 11. Open items for the owner

1. ~~Sign-in method~~: decided 2026-12-06 (#64): Truecaller one-tap when installed, else phone number (SIM hint) with auto-read OTP, plus Google and, on iOS, Sign in with Apple. Sign-in comes first (#63). Implemented by #78: Firebase Auth plus backend session (§6). Open: Truecaller SDK Play compliance and privacy-policy entry (#64).
2. ~~Ledger encryption~~: decided 2026-12-06, encrypted from the first build with SQLite3MultipleCiphers (#56).
3. **India user choice billing:** use it or Play Billing only. This is a business call; the backend design is the same either way.
4. ~~Which features are premium~~ (decided 2026-12-06, #65, #66, #70; prices #78: ₹99 a month, ₹799 a year, 7-day trial: split limit of 3 a day, countdown on the 4th and 5th, block from the 6th; core analytics free; the premium list is set): decides how much is server-backed (crack-proof) versus on-phone (hardened).
5. ~~Hosting provider and region~~: decided 2026-12-06 (#78): AWS Mumbai (ap-south-1) when deployed. Deployment is out of scope for milestone 2 (#77); build and run locally.

## Sources (checked 2026-12-06)

- Google Play Billing security and verification: https://developer.android.com/google/play/billing/security
- Play Developer API, subscriptionsv2: https://developers.google.com/android-publisher/api-ref/rest/v3/purchases.subscriptionsv2/get
- Real-time developer notifications: https://developer.android.com/google/play/billing/rtdn-reference
- Play payments policy: https://support.google.com/googleplay/android-developer/answer/9858738
- App Store Server API and Notifications V2: https://developer.apple.com/documentation/appstoreserverapi , https://developer.apple.com/documentation/appstoreservernotifications
- Play Integrity verdicts and setup: https://developer.android.com/google/play/integrity/verdicts , https://developer.android.com/google/play/integrity/setup
- App Attest: https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity , https://developer.apple.com/documentation/devicecheck/validating-apps-that-connect-to-your-server
- Flutter obfuscation: https://docs.flutter.dev/deployment/obfuscate ; R8: https://developer.android.com/build/shrink-code
- Network Security Config: https://developer.android.com/privacy-and-security/security-config
- freeRASP for Flutter: https://github.com/talsec/Free-RASP-Flutter
- OWASP MASVS, ASVS 5.0, API Security Top 10 2023: https://mas.owasp.org/MASVS/ , https://asvs.owasp.org/ , https://owasp.org/API-Security/
- CERT-In directions: https://www.cert-in.org.in/Directions70B.jsp ; DPDP Rules 2025 summary: https://www.taxmann.com/post/blog/analysis-indias-dpdp-act-and-rules/ (secondary source; read the Gazette before launch)
