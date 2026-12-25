# Fincy — Security rules

The security rules for the app, the backend and payments. Read this before you touch payments, premium features, sign-in, the backend API, storage, networking, or release builds.

Status: written 2026-12-06 from decisions #51 and #52. Payments, premium and sign-in were built in app milestone 2 (branch `feat/app-milestone-2`, pending merge); §4.6, §6 and §7 record what was built and where it differs from the design. Nothing here has run against real Google, Apple, Firebase or Truecaller services yet. Rules marked **MUST** are binding; **SHOULD** needs a written reason in the PR to skip. External facts (store APIs, Indian law) were checked on 2026-12-06; re-check the ones marked *(re-check)* before launch.

Related: privacy rules in `ARCHITECTURE.md` §10, Play rules in `GOOGLE_PLAY_COMPLIANCE.md`, traps in `COMMON_FOOTSHOTS.md`, checks in `REVIEW_CHECKLIST.md`.

## 1. Threat model

**What we protect**

| Asset | Where it lives | Worst case |
|---|---|---|
| SMS-derived financial data | Phone (ledger), synced fields on the backend | Leak of a user's spending history |
| Credentials and OTPs | Never stored (dropped by the native gate) | Account takeover elsewhere |
| User accounts and sessions | Backend | Takeover of a Fincy account and its synced data |
| Paid entitlements | Backend (source of truth) | Premium used without paying; revenue loss |
| Store and signing keys | dotenvx-encrypted env files (`DECISIONS.md` #79), Play/App Store consoles | Fake purchases, malicious app updates |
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

"Payments" here means users buying Fincy premium. Fincy still never makes, routes or touches money transfers (`PROJECT_OVERVIEW.md`); settle-up is a manual record only (#93) and opens no UPI app.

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
2. **Restore and new devices.** The app sends the store's current purchases to the same endpoint; the backend re-verifies and links them to the signed-in account. One purchase belongs to one Fincy account. An App Store subscription can move to another account (#207, §4.6).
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
- Sandbox and production purchases **MUST** never mix: production rejects sandbox receipts, except from the configured store reviewer accounts (#206, §4.6).
- Rate limits: purchase endpoints 10 requests per minute per user, webhooks unlimited but authenticated.

### 4.4 Keys and secrets for payments

- Google: a dedicated service account with only the Play Developer API permission it needs (view financial data, manage orders) and a separate one for Play Integrity decoding.
- Apple: the In-App Purchase key (`.p8`), key id and issuer id; App Store Connect notification URLs per environment.
- Stored in the dotenvx-encrypted `backend/.env.production` (committed only encrypted, #79), never in plaintext in the repo and never in the app (`COMMON_FOOTSHOTS.md`). The private keys (`DOTENV_PRIVATE_KEY_PRODUCTION`) live only in the owner's local `.env.keys` and in the deployment platform's secrets, never in git. Rotated yearly and on any staff change, and at once if a private key leaks: the encrypted values stay in git history, so rotate every secret in that file, not just the key.

### 4.5 Tests

- Unit: state mapping for every store state and notification type; idempotency (same token twice, same notification twice, out of order); account-link mismatch; `linkedPurchaseToken` revocation; unknown state → no access.
- Integration: Play license testers and test cards; App Store sandbox and StoreKit test configuration; a recorded set of signed notifications replayed through the webhook.
- A test that no endpoint grants access from client-supplied fields.

### 4.6 As built (milestone 2, 2026-12-06)

Where the code differs from or settles the design above:

- **Entitlements: one row per user per source** (`entitlements` keyed on user and source: `store`, `referral` or `comp`), not one row per user and entitlement. Premium is the best of the user's rows (the one that grants access longest), except that a referral row is left out while the store row grants access. `entitlement_events` is append-only.
- **A referral month is not spent while a paid plan runs (#72):** granted during store access, it starts where that access ends (and stacks after a month already waiting). When the store access end moves (purchase during a running month, renewal, refund, hold), the unused referral time moves with it, in `recomputeStoreEntitlement`. A renewal that reaches the server late costs the month the delay (the daily reconcile bounds a lost notification to about a day). A free trial counts as store access; a comp grant does not. Months already overlapping a plan when this shipped are not restored.
- **Complimentary Premium (comp grants, #113, built 2026-12-09):** support can grant Premium without a store purchase, for test accounts and goodwill. Server-side only: the grant is made by an operator from the CLI (`npm --prefix backend run comp:grant` / `comp:revoke`, `OPERATIONS.md`), which needs the decrypted backend env (database access); there is no HTTP route and no app switch, so nothing in a release build can turn it on. Each grant is a `comp_grants` row (who granted it, the reason, start, end or open-ended, `revoked_at`); the `comp` entitlement row follows the longest running grant, and every grant and revoke writes an `entitlement_events` row with actor `support`. A comp grant merges with a store purchase (longest access wins); revoking it leaves the purchase. The token's `source` claim is `comp`, and the app shows no store-subscription warning for it. Account deletion removes the user's comp grants. Grants only a live account (not deleted) found by E.164 phone or user id.
- **Webhooks are processed inline**, not enqueued: the endpoint verifies, stores the notification (`store_notifications`, with `notification_type` and `purchase_id`), re-reads the store state, updates the entitlement and answers non-2xx on failure so the store retries. The raw signed payload is stored for replay and **purged after 30 days** by the daily reconcile job (`signed_payload` becomes null).
- **A first Google purchase can be granted by the webhook** (built 2026-12-23): a subscription notification for a token the backend has never seen is read from the Developer API and, when it gives access and its account link names a live user, recorded and acknowledged under the same checks as `/purchases/google`. Anything else stays `unknown_purchase`; a store outage answers 503 so Pub/Sub retries.
- **The Android app recovers unverified purchases** (built 2026-12-23): at start, on resume and after sign-in (at most once a minute, never while signed out or during a buy or restore) it asks Play for paid, unacknowledged purchases and posts them to `/purchases/google`. It shows nothing and completes one only after the server accepted it; a refusal, including `409 purchase_owned`, leaves it unfinished. iPhone needs none: StoreKit redelivers unfinished transactions at launch.
- **Account link is required.** A purchase is claimable only if its store account link equals our user id: the app sets `obfuscatedAccountId` (Google) and `appAccountToken` (Apple) to the id from `GET /v1/me`. A purchase without the link is rejected (`400 account_link_missing`) and cannot be claimed later; Google refunds it if not acknowledged. A plan bought again on the Play Store's own subscriptions page names the account only in `outOfAppPurchaseContext` (the expired plan's link), and only until it is acknowledged: the backend reads it there, and afterwards the purchase row says whose it is. A link that names another user is rejected (`409 purchase_owned`), except where an App Store subscription moves (see "An App Store subscription moves between accounts" below). Apple notifications without a UUID are rejected (`400 invalid_notification`).
- **A deleted account takes nothing.** An access token outlives the deletion by up to 15 minutes. A purchase posted with it, during or after the deletion, answers `401 unauthorized`: nothing is written or acknowledged (Google refunds an unacknowledged purchase), and the store's later notifications about it stay `unknown_purchase`.
- **An App Store subscription moves between accounts (#207).** Apple keeps one `originalTransactionId` per Apple ID, so a second Fincy account on that Apple ID shares the row. It moves only on a verify or restore call, under the purchase lock, after the server read the current transaction from Apple:
  - old owner **deleted**: to the account that presents it, when the current `appAccountToken` names that account or a deleted one. The token naming a deleted account proves nothing about the presenter; possession of an Apple-signed transaction of that subscription is the evidence.
  - old owner **live**: only once their stored period has ended, and only when the current `appAccountToken` names the presenting account, which means the period was bought from that account. A restore that still carries the old token is refused (`409 purchase_owned`).
  - The user rows are read `for share` through the move, so an account deletion waits for it and then erases what it wrote; an account already deleted, or being deleted, takes nothing (see "A deleted account takes nothing" above).
  - The old owner's `store` entitlement expires in the same transaction (event reason `purchase_moved`). Google purchases never move.
  - A webhook or reconcile answer carrying a token that is neither the owner's id nor the one stored with the row is not applied (a revocation still is), so what a second account bought never extends the old owner; it waits for that account to present it.
- **Sandbox:** `STORE_ALLOW_SANDBOX=true` is rejected by the config check when `NODE_ENV=production`.
- **Store reviewers (#206):** `STORE_REVIEWER_USER_IDS` (comma-separated Fincy user ids, empty by default, validated as ids, never logged) lists the only accounts that may use sandbox or Google test purchases where sandbox is off. Verify, restore and the first-purchase webhook refuse anyone else (`400 invalid_purchase`). Webhooks and the daily reconcile do not apply a sandbox answer that would give access to an account not on the list: the row is left as it was, so access already given ends with its short sandbox period. A sandbox refund or expiry is still recorded. With a non-empty list the Apple client verifies both environments, production first. Operator steps: `OPERATIONS.md`, "Store review".
- **Entitlement token:** Ed25519, `exp` is the smaller of now + 24 h and the entitlement's `valid_until`, so a lapsed subscription cannot outlive its token. The app checks the signature, the `sub` (must equal the signed-in user's id from `GET /v1/me`) and `exp`.
- **A purchase sheet that does not open** (the plugin call returns `false`) is an error, so Buy and Restore are not left waiting for an update that never comes.
- **Offline grace:** 72 hours after the token's `exp`, judged against a high-water time that only backend times raise (the token `iat`); the device clock is never written to it. A set-back device clock therefore cannot extend grace, and a one-time forward jump neither blocks a paying user nor sticks. Sign-out clears the token and its owner; a cached token counts only if its `sub` matches the account that refreshed it.
- **Revocation is sticky:** a revoked purchase (`revoked_at`) is reinstated only when the store says access is back and the store event time (Google `eventTimeMillis`, Apple `purchaseDate` or `signedDate`) is later than `revoked_at`. A verify call with no event time never reinstates. Apple keeps the same `originalTransactionId` on resubscribe, so a refunded user who resubscribes with the same Apple id stays revoked until a newer webhook or the reconcile job (which re-reads Apple purchases revoked in the last 365 days) reinstates it. A `linkedPurchaseToken` revokes only the same user's old purchase.
- **A pending payment (UPI, cash) is not busy** (built 2026-12-25): the app shows that it waits for confirmation and keeps Buy off for every plan, so nobody pays for two; Restore and the recovery above still run, and pending purchases are never posted to the server. On Android the recovery query is the truth: a pending purchase it no longer lists turns Buy on again, one it still lists keeps Buy off (also after a restart), and a failed query changes nothing. iPhone has no such query: the state ends with the store's next update or at the next launch.
- **Purchase completion:** the app completes (finishes) a store purchase only after the server accepted it. `409 purchase_owned` also completes it (except during the quiet recovery above); `400 account_link_missing` does not (Play refunds it), and the message is shown once per transaction per session.
- **Reconcile job:** pg-boss queue `billing-reconcile`, daily 03:00; it expires lapsed entitlements (each user locked and re-read), retries unacknowledged Google purchases and purges old notification payloads. Reconcile and webhooks never write entitlement rows, account links or events for a deleted user.
- **Not built:** `integrity_verdicts`, Play Integrity and App Attest gating (§5.3) and the on-phone hardening list (§5.4). The token is issued without an integrity proof for now. Pub/Sub OIDC audience and service account come from config (`GOOGLE_RTDN_AUDIENCE`, `GOOGLE_RTDN_SERVICE_ACCOUNT_EMAIL`); Apple roots are in `backend/certs/apple`.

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

- **MUST:** short-lived access tokens (15 minutes, Ed25519 JWT) and rotating refresh tokens (30 days, single use, bound to the device key). Reuse of an old refresh token revokes the whole session family, with one exception (#210): for 10 minutes after a rotation the same device may present the token it just rotated, if the replacement was never used. The unused replacement is then retired and a new one issued.
- **MUST:** tokens stored only in Android Keystore-backed storage or the iOS Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), never in shared preferences or plain files.
- **MUST:** sign-out revokes the refresh token on the server; "sign out of all devices" exists; deleting the account revokes everything.
- **MUST:** phone OTP: 6 digits, 5-minute expiry, at most 5 attempts per code, rate limits per number, per device and per IP, and OTP sends capped per day. Firebase Auth enforces the OTP limits; confirm its settings meet these values.
- **SHOULD:** step-up checks (fresh sign-in or biometric) before export, account deletion, adding a device and changing the phone number.
- **SHOULD:** an optional app lock (biometric or device PIN) on opening Fincy.
- Passwords, if ever used: Argon2id, breached-password check, no length cap below 64.

As built (milestone 2):

- **Sign out of all devices:** `POST /v1/auth/logout-all` revokes every refresh-token family and device, and deletes all of the user's push tokens in the same transaction. The app offers it in settings.
- **Identity conflict:** a sign-in whose Firebase uid and verified phone number point at different users, or whose number is already linked to another uid, answers `409 identity_conflict`. There is **no automatic account merge** in milestone 2.
- **Emulator host:** `FIREBASE_AUTH_EMULATOR_HOST` is rejected by the config check in production.
- **Rate-limit keys:** per-number and per-uid keys are SHA-256 hashes, so the limiter table never holds a phone number. Limits default to 5 per minute per IP (token refresh: 300 per minute per IP, because many signed-in phones share one carrier NAT address), 10 per minute per device, 10 per hour per number. A dropped database connection in the limiter pool is logged (error name only) and the process stays up.
- **Provider outage:** an unconfigured or unreachable Firebase or Truecaller answers `503 provider_unavailable`, not 500 and not 401.
- **Tokens:** access tokens are `typ: at+jwt` (checked on verify). An access token stays valid up to 15 minutes after logout or delete; `GET /v1/me` also checks `deleted_at`.
- **App lock:** optional, off by default, `local_auth` (biometric or device PIN, no separate in-app PIN). It applies on a cold start, after sign-in and after 60 seconds in the background or when the clock was set back while away. With the lock on, a phone that can no longer check (no screen lock) stays locked with a message; it never opens the app. No page, sheet, popup or push text opens over the lock: a tapped notification is held until the unlock and dropped on sign-out.
- **App switcher (#84 of the 2026-12-22 audit):** with the lock on, `PrivacyCover` covers the screen whenever the app is not in front, and `setHideInRecents` asks Android 13 and newer to keep no recents picture. **Limit:** on Android 12 and older the picture may be taken before the cover is drawn; only `FLAG_SECURE` closes that, and it also blocks the user's own screenshots. The payment popup activity is not covered.
- **Step-up in the app:** Google and Apple re-run their sheet; phone sign-in counts only if it was less than 4 minutes ago, otherwise the in-app re-verify screen (`/reverify`) asks the user to type their number (`/v1/me` returns it masked, so nothing is unmasked), sends a Firebase OTP to it and passes the fresh ID token to `DELETE /v1/me`; the backend compares the verified number with the stored one (so a Truecaller-only account re-verifies its own number), and the app signs Firebase out afterwards. The backend step-up window is 5 minutes.
- **Security notices:** a new-device sign-in for an existing number records a `security_events` row for the previous device. Nothing delivers it yet (no push channel).
- **Entitlement token claim:** the device claim is named `dev` (§5.2), signed by the backend and covered by tests.
- **Proxy hops:** `TRUST_PROXY_HOPS` is required in production (no default; `0` is allowed when set explicitly), so per-IP rate limits read the real client address.
- **Saved copy of the split data (#167):** the split popup draws from `split_snapshot_<owner>` in the secure key store (Keychain / Keystore-backed `KeyStore`, with an index key so the wipe can erase every owner's copy, like pending people). It holds the user's id, group names and ids, and the names and orb colours of people they split with. It never holds a balance, a phone number or an amount. Both wipes (explicit sign-out, account delete) and the fresh-install wipe remove it; a forced sign-out keeps it, the same as pending people. Unreadable bytes read as no copy.
- **Local data on sign-out and user switch:** an explicit sign-out warns, then wipes the ledger, budgets, rules, pending people, the saved copy of the split data, entitlement cache and first-run flag; a forced sign-out keeps them. A sign-in by a different user than the stored data owner wipes first. An unreadable owner key never wipes (the sign-in stops with a retry and the session is dropped), because a transient key-store error must not delete user data (principle 4). A new owner that cannot be stored stops the sign-in the same way. Every start (app, background read, popup) also compares the stored session's user (the access token's `sub`) with the data owner: a mismatch (an account switch the app was killed in) or an unreadable owner starts signed out, so nothing is read and the next sign-in wipes first. No stored owner (an older install) starts as before.
- **Lost refresh reply (#210):** `POST /v1/auth/refresh` accepts the just-rotated token again for 10 minutes from the first rotation (a retry does not extend it), from the same device id, while the family is live and its replacement is unused. The replacement is marked used and revoked, so presenting it later is reuse and revokes the family. Everything else (later, another device, replacement already used, an older ancestor, a revoked or signed-out family) revokes the family. Checks run under a per-family advisory lock and the row lock on the presented token; sign-out, sign-out of all devices and account deletion take the same family locks, before the user row and token rows, so a refresh committing at that moment cannot leave a live token behind or deadlock with them. A sign-in holds the user row: sign-out of all devices waits for it and revokes its session, and a sign-in that meets a deletion opens a new account. Cost: a thief who has the rotated token and the device id can get a session inside those 10 minutes; the owner's next refresh ends the family, so the thief cannot refresh again, but an access token already issued stays valid until it expires (up to 15 minutes after issue).
- **Session length:** refresh rotation is sliding 30 days with no absolute cap.

### Account deletion policy (as built)

`DELETE /v1/me` runs in one transaction. The user row is soft-deleted and anonymised (phone, Firebase uid, Truecaller id, name and email nulled, so the number can sign up again); because it is a soft delete, database cascades do not run and each module cleans up explicitly (`cleanupDeletedAccount`, `src/modules/wiring.ts`). The Firebase users are then deleted (the stored uid and the uid of the step-up token when it differs: a Truecaller-only account's re-verify creates its own Firebase user) and renewal of the user's active Google Play subscriptions is cancelled (`purchases.subscriptionsv2.cancel`). Both run from pg-boss jobs (queue `account-deletion-followups`, `src/modules/auth/deletion-jobs.ts`) queued in the delete transaction, so a crash cannot lose them. A failure is retried with backoff (a minute, doubling to 6 hours, 60 retries) and logged as `firebase_delete_failed` or `play_cancel_failed`, code words only. A job holds one id (the anonymised user id, or the Firebase uid) and is deleted on success; one that exhausts its retries logs `account_deletion_followup_failed` with the follow-up kind only (alert on it) and stays as `failed` until pg-boss removes it (7 days). A token Google rejects (400, 404, 410) is not retried, and a Firebase uid that a new live account has signed in with is left alone. Apple cannot be cancelled server-side, so the app warns first and links to the App Store subscriptions page (a user who deletes and signs up again cannot restore that purchase until it expires). The delete screen also warns for a Play subscription. Purchases of a deleted account stay owned by it: a new account cannot adopt them. `204` is sent without waiting for the photos to leave the store. A profile save (`PATCH /v1/me`, `/v1/me/registry-opt-in`) locks the live user row, and a bank request is inserted only for a live one, so an access token that outlives the account writes nothing back (`401`). The app then wipes the local ledger, tokens and device-only pending split people.

| | What |
|---|---|
| **Deleted** | refresh tokens, devices (ids and attestation keys are re-linkable), security events, registry votes, bank requests, group memberships, groups where the user was the only member (with their splits), old group-invite code rows the user created (the unused `group_invites` table), split counters and tickets, referral rows where the user was the referrer, the user's referral code, all entitlement rows, comp grants, `store_purchases.account_link` and `raw_last_verified`, note text on splits and settle-ups the user created (not other people's notes), the photos the user uploaded (detached from their split or group in the delete transaction, so nobody else can read them from that moment; removed from the store right after the reply, or by the hourly purge job if that fails) |
| **Anonymised** | the user row (keeps only language, orb hue, registry opt-in and timestamps, no direct identifier); splits, shares and settlements keep only the anonymous user id so other members' balances still add up |
| **Kept** | `store_purchases` (state, expiry, store ids: refund and webhook mapping, financial record); the referral row where the user was the referee (ids and `referee_hash`, an HMAC-SHA256 keyed with `REGISTRY_PEPPER` over the phone number, or the Google or Apple user id (`sub`, from `firebase.identities` in the verified token), which stays the same when the account is re-created; rows written earlier are keyed on the Firebase uid and are still matched; it holds no clear identifier and exists only so one person cannot redeem a referral again after delete and re-sign-up, fraud prevention; the row is removed if the referrer deletes their account, so a referee could then redeem once more, which costs the referrer their account and is accepted); append-only `entitlement_events` (ids and states) |

Why: split history belongs to the other members too, and the financial and audit rows are needed to match store refunds and webhooks. Retention periods for the kept rows, and whether append-only audit rows fit a DPDP erasure request, are open (§11). After deletion, reconcile and webhooks update only state, expiry and `revoked_at` on a deleted user's purchases and never reinstate access.

### Gmail link (`DECISIONS.md` #103)

- **Scope and token.** Only `gmail.readonly`, requested on the device through `google_sign_in`. No server, no client secret, no refresh token and no server auth code (`authorizeServer` is never called), so Fincy's backend cannot read mail. Background paths (each sync on open and resume, the background read for payment alerts (#159), and the revoke inside a wipe) never show a Google screen: they ask the account-less `authorizationClient.authorizationForScopes([gmail.readonly])`, which never prompts, for a short-lived access token, then check whose mailbox it opens with Gmail `users/me/profile` (`emailAddress` equal to the linked address, case-insensitive) before any mail is read. A missing token, a missing address or another address is "Reconnect Gmail" and nothing is read. `attemptLightweightAuthentication()` is never used in the background: on Android it falls back to a bottom-sheet account picker. Once in "Reconnect Gmail", a resume does not ask Google again; only a tap (Reconnect, Sync now) does. The token lives in memory for that run and is never stored or logged. **Background read (#159):** `GmailSync.pollBackground()` runs inside `CatchUp.background()` and uses the silent token only (10 s token timeout), never prompts, is incremental only (skipped until the first backfill is done or when a rescan is needed) and never changes the visible Gmail state. It has a 30 s budget (on timeout it saves no progress) and each Gmail request times out after 15 s, so it ends well inside `ReadWorker`'s 60 s limit. The Gmail listener (`GmailWake`, `com.google.android.gm`) uses only the fact that a notification was posted to wake a check; it never reads the notification's title, text or extras. A token Gmail refuses is dropped with `clearAuthorizationToken` and asked for once more, then the state is "Reconnect Gmail".
- **What is stored.** In secure storage (`KeyStore`): the linked address and the time the last run began. In the engine database, only for mail that was a payment: the transaction row, its source event (amount, date, bank, last four, counterparty, reference, the sender address) and the Gmail message id, kept while Gmail is linked and after unlink when the user keeps the rows. While linked, mail a run read that was no payment (unknown or rejected) leaves a source event with its message id and sender address so a rerun does not fetch it again; unlink always deletes those (`deleteUnusedEmailEvents`), and "remove email-only" deletes the email-only rows and their events too. Never stored: subjects, bodies, queries or any other header. The text stays in `RawText` and is dropped after parsing.
- **Who sent a mail (#226).** The `From` header is read by `fromAddress`: quoted names and comments are never the address, and a header with two addresses (a display name equal to the address is one) or an open quote, comment or bracket is dropped. The parser then needs one `@` and a full host. A bundled domain added under #226 is `strict`: its mail counts by itself only as a plain, current alert: no offer, reminder, summary or pending word in or before the sentence with the amount, no loan or EMI pitch after it, and no offer, reminder or statement subject; the rest is held for review. A sender the user added is trusted.
- **What is never sent.** Email text, subjects, headers and the sender list never go to the backend, analytics or crash reports. The Gmail client is plain `http` to `gmail.googleapis.com`, plus `oauth2.googleapis.com/revoke` (the token in the POST body) for a wipe; errors carry an HTTP status, never a body.
- **Unlink.** Cancels and awaits a running sync (a generation token: nothing is ingested or written after), clears the two stored values, then revokes the consent. From the Unlink screen (a user tap) the account is rebuilt first (`attemptLightweightAuthentication`, then the picker if needed) because `GoogleSignIn.disconnect` on Android revokes only accounts cached this run, then `disconnect()`. Sign out and account deletion (`wipeLocalData`) stop the sync and forget the link, then empty the notification queue, before they wipe the ledger (a resume in between finds nothing to read into the fresh database), and revoke last, time-boxed. They never show a Google screen: they revoke the account-less token at `oauth2.googleapis.com/revoke` only when it opens the linked mailbox, and skip the revoke when there is no such token. If Google does not confirm, local state is cleared anyway and the Unlink screen tells the user to remove Fincy at myaccount.google.com/permissions; the privacy policy promises no more than that. It always deletes every email event no transaction uses (`deleteUnusedEmailEvents`); with the option, it also deletes transactions whose every event is email (`deleteEmailOnlyTransactions`).
- **Disclosure.** The in-app disclosure (onboarding step `email`, and the Settings page) comes before Google's consent screen. The privacy policy carries Google's Limited Use statement.
- **Testing mode.** Until Google verifies the restricted scope only listed test users can link, and grants expire after 7 days (`GMAIL_SETUP.md`).

### Statement import

- **What is stored.** Only the rows added to the ledger (amount, direction, day, payee, reference, balance) on the `statement` channel. The statement text, the PDF and its password are never stored, logged or sent; logs carry counts only.
- **Stays on the phone.** Statement rows are not synced to the backend or sent to analytics, like Gmail rows (`DECISIONS.md` #110).

## 7. Backend and API rules

Based on OWASP API Security Top 10 (2023) and ASVS 5.0.

- **Object-level authorisation (API1):** every query is scoped by the authenticated `user_id` in the data layer, not by ids from the request. A test per endpoint proves user A cannot read or change user B's rows.
- **Property-level authorisation (API3):** request schemas (zod) are strict (`.strict()`), so unknown fields are rejected; responses are built from explicit DTOs, never raw ORM entities.
- **Input:** zod at every boundary (already the rule); body size limit (100 KB default); no raw SQL with string building (MikroORM parameters only).
- **Resource limits (API4):** rate limits per IP, user and device (PostgreSQL-backed in milestone 2, Redis later); stricter on sign-in, OTP, purchases and exports; pagination with a max page size.
- **Registry privacy (built):** the app sends a salted SHA-256 of the normalised UPI id (the salt ships in the app, so this only obscures). Only general categories are accepted: never `health` (#20) or `investments` (#213). The server never stores that value: it stores `HMAC-SHA256(REGISTRY_PEPPER, client hash)`, where `REGISTRY_PEPPER` is a server-only secret (at least 32 characters, required in production, never in the app), so a leaked table cannot be matched against guessable UPI ids offline. Both `POST /v1/registry/votes` and `GET /v1/registry/:upiHash` require the user's registry opt-in. A summary is returned only from 5 or more distinct opted-in voters; below that the answer is `{ total: 0 }` (a real count of 1 to 4 could identify a voter). Opting out stops a user's votes counting but does not delete them; account deletion does.
- **Split and settlement reach:** outside a group, the caller and every other participant must share a current group or have an accepted connection (403 `not_connected`), so a leaked user id cannot be used to write into someone's balances. Two exceptions, both only paying down an existing open balance (right direction, at most the open amount), recorded by the other party to that balance: a settle-up without a group with someone no longer connected (they left a shared group still owing), and a settle-up with a deleted account (#40). `POST /v1/groups` follows the same rule for `memberUserIds` (the creator is always added); people new to you join by accepting an invite (there is no join-by-code, #183). Inside a group the caller only has to be a member (#171): any member may record a split they are not part of, because every payer and share holder must still be a member. The non-group rule stays because there nothing but the caller's own participation stops them writing into two other people's balances.
- **Retry ids:** a `clientId` is looked up only together with the caller's own user id, and the answer goes through the normal read check, so it cannot reveal another user's split or settlement. The phone keeps the ids of unanswered saves in secure storage (`settle_tries`), a settle-up's with the other person's user id and the group id, and a split's with a SHA-256 of its content, nothing else; the local wipe empties it.
- **Files (splits full, #179):** `GET /v1/files/:id` answers 404, not 403, unless the caller uploaded the file, or is a current member of its group (for a group photo, a pending invitee also), or took part in its split or is a current member of its split's group. A member who left reads nothing except files they uploaded. Uploads accept only JPEG, PNG and WebP by magic bytes, at most 5 MB, at most 4 per split; camera metadata (EXIF with GPS, XMP, IPTC, comments, anything after the image) is removed before storing, keeping only the JPEG orientation (`image-metadata.ts`; photos uploaded before 2026-12-23 keep theirs); a file can be attached only by its owner and only once; uploads are rate limited (30 per minute). S3 is a private bucket in `ap-south-1` with public access blocked and SSE-S3 (`AES256`) on every object; the app's IAM role gets only get, put and delete on the objects, plus `s3:ListBucket` on the bucket itself (without it S3 answers a missing key with AccessDenied, which the API would turn into a 500 instead of a 404). Files are served only through the API, never by a public or pre-signed URL. Account deletion removes the user's files.
- **People lookup (#177):** `POST /v1/people/lookup` is limited to 20 per minute and 200 per day per user, so it cannot enumerate who is on Fincy. It answers only on-Fincy or not (with name and avatar hue), and matches live accounts only. The number is never stored, never logged (the backend has no HTTP request logger and the error handler logs codes only) and never put in an error. A test spies on every console method and checks that no digits appear. Numbers of people not on Fincy stay on the adder's phone.
- **Push tokens:** a token is a device identifier tied to the user. It is kept in `push_tokens` (unique per device and per token; a token that moves to another user moves its row), accepted only from a signed-in device (`403 device_signed_out`, since an access token outlives "sign out everywhere" by up to 15 minutes), removed on sign-out and on account deletion, and deleted when FCM reports it unregistered. Push bodies carry names and amounts, never phone numbers or SMS text; the `push.send` job holding one is deleted once sent or after its last retry. A job no worker finishes is removed after an hour if never picked up, or at pg-boss's next maintenance pass (daily) if it expired mid-send; the notification data carries ids only; the user can switch split pushes off (`split_push`).
- **Config in production:** an unset `NODE_ENV` counts as production (the `dev` and comp npm scripts default it to `development`). The server refuses to start without the database, JWT, registry, `TRUST_PROXY_HOPS`, `BLOB_BUCKET`, `FIREBASE_PROJECT_ID`, Google Play (package name and service account) and `ENTITLEMENT_PRIVATE_KEY` settings, naming the missing variables only; `STORE_ALLOW_SANDBOX` and `FIREBASE_AUTH_EMULATOR_HOST` are rejected.
- **Errors:** generic messages; never return or log `err.message` from parsers (`COMMON_FOOTSHOTS.md`); correlation id in every response.
- **Transport:** TLS 1.2+ only, HSTS, no HTTP listener in production; CORS disabled (mobile clients only); security headers via helmet.
- **Webhooks and server-to-server:** authenticate every inbound call (OIDC for Pub/Sub, signed JWS for Apple); allowlist outbound hosts (Google and Apple APIs) to limit SSRF (API7).
- **Database:** separate roles for migrations and the app; the app role has no DDL and no DELETE on audit tables; encryption at rest on the managed database and backups; backups tested by a restore every quarter.
- **Secrets:** dotenvx-encrypted env files in git (#79; `tool/check-env-encrypted.sh` fails CI on plaintext), private keys only in a local `.env.keys` and as `DOTENV_PRIVATE_KEY_*` in CI and deployment; `.env.keys` is git-ignored; a leaked key means rotating every value in that file; env vars injected at runtime by `dotenvx run`; no secrets in logs, errors or client responses.
- **Original SMS view (#102):** the message body is read from the inbox on demand, by stored inbox id and received time, for display on the phone only. It is never stored, logged, cached or sent.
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
| PAYMENT ALERTS (#143-#147, 2026-12-10) | **Yes button (#162):** `AlertAcceptReceiver` is `exported="false"` and reached only by its own `FLAG_IMMUTABLE` PendingIntent; the action requires the device to be unlocked (`setAuthenticationRequired`, Android 12 and later; older versions have no such gate, and the tap writes only the category the notification shows); its queue holds ledger ids and category keys only. **Swipe (#169):** a swipe says yes only on an unlocked device (OS rule plus an `isDeviceLocked` check in the receiver), only for a single swipe, and only well before the notification clears itself; the receiver only records the swipe and `SwipeSettleWorker` judges it after the 0.5 s hold (#172), only while payment alerts are on; `PendingSwipes` holds ids, category keys and times only. **Notification privacy (built):** a payment notification can be read by anyone who sees the lock screen, so each notification is `VISIBILITY_PRIVATE` and its public version says only "New payment" (no amount, no payee); the full text shows only on an unlocked device. With hidden amounts on, the text itself is masked ("₹ ••••"), the summary total too. `SmsReceiver` is `exported` only for the system (`BROADCAST_SMS` permission), starts nothing unless the alerts switch is on, gates the SMS in memory and stores nothing. **Popup shell (#167):** before the ledger opens (and before the app-lock prompt) the popup shows only the notification's own text: the amount and payee from the `paise` and `payee` intent extras, which go only to the explicit, non-exported `PopupActivity`, are never logged, and are 0 and empty when Hide amounts is on. `PopupActivity` is `exported="false"`; a body tap passes only `/txn/<id>`, and `MainActivity` accepts only that exact shape from the exported activity. Notification `PendingIntent`s are `FLAG_IMMUTABLE`. **Popup app-lock gate (built):** with the app lock on, `PaymentPopup` asks for the unlock first (`authenticatorProvider`, "Unlock to continue") and shows no payment data until it passes; a failed unlock closes the popup. Signed-out users see "Sign in to split" or "Sign in to change the category" and "Open Fincy". **Known limits:** on Android 10 and older the device-PIN fallback of the app lock can finish the `noHistory` popup while the unlock sheet is showing, so the popup closes mid-unlock (nothing is shown). On iOS the lock-screen privacy of an alert depends on the user's "Show previews" setting, which Fincy cannot override. **Secondary engines never fresh-start:** the popup and background engines open the ledger with `allowFreshStart: false`. If a key or the DB file is missing, or the key does not open the file, they stop with `FreshStartRefused` before writing any key and never set the file aside or create a new DB; only the app engine may do that. A headless background read treats an app-lock `Locked` user as Ready because it shows nothing on screen; a locked live app engine reads for the background alerts the same way (never while signed out). `openAppAt(route)` from the popup is allow-listed to `/txn/<digits>` and `/paywall`. |
| NOTIFICATION LISTENER (#104) | `FincyNotificationListener` is exported only because the system binds it, guarded by `BIND_NOTIFICATION_LISTENER_SERVICE`. It reads only the 78 allowlisted payment and bank packages (never an SMS app), applies the SMS gate, and queues five fields (package, title, text, time, key) in `noBackupFilesDir`, capped at 500, deleted once drained. Text is never logged and leaves the phone only as parsed transaction details, like SMS. The gate patterns the app pushes are stored there too (configuration, not text). Turning the access off in Android settings stops delivery. |
| SCAN TO PAY (#89, switched off by #92 and #94, 2026-12-08; applies only if it is turned on again) | While it is off the app has no `CAMERA` permission and no scan entry point, and every scan route goes to Home. The scanner opens without the app lock (it is a quick-launch entry point) but shows no financial data, and closing it while locked goes straight to the lock, never to Home. Nothing else is reachable from it while locked. QR parsing is strict and rejects tampered input: UPI URIs with repeated keys, control characters or userinfo, and Bharat QR without a valid mandatory CRC; the payee shown is parsed from the QR, a scanned UPI URI is forwarded as scanned and a Bharat QR is converted to a `upi://pay` URI from its parsed fields. Only `upi://` is handed to another app (Android and iOS guard the scheme); `http`, `intent:`, `tel:` and other schemes are refused. Images are never stored or sent (`GOOGLE_PLAY_COMPLIANCE.md` section 3.2). Scan details live only in the encrypted ledger. |
| CODE | Release hardening (§5.4); minimum OS versions kept current; third-party SDKs vetted (none may see SMS-derived data, `GOOGLE_PLAY_COMPLIANCE.md`). |
| RESILIENCE | Play Integrity, App Attest, runtime protection signals (§5.3–5.4). |
| PRIVACY | `ARCHITECTURE.md` §10 rules stay in force; integrity and security signals carry no message content. |

## 9. Data protection and Indian law

- **DPDP Act 2023 and DPDP Rules 2025:** the rules were notified on 2025-11-13. Most duties (notice, consent, security safeguards, breach reporting, user rights, erasure) apply from **2027-05-13** *(re-check: MeitY has discussed shortening timelines)*. Fincy must have, before launch: a clear consent notice per purpose; erasure when consent is withdrawn or the purpose ends; reasonable security safeguards (encryption, access control, monitoring, backups); and breach notices to affected users and the Data Protection Board without delay, with a detailed report to the Board within 72 hours.
- **CERT-In directions (2022):** report listed cyber incidents to CERT-In within 6 hours of noticing them; keep ICT logs for 180 days; sync clocks to NIC/NPL time; name a point of contact.
- **Play Data safety and Apple privacy labels** declare the security practices: encryption in transit, deletion on request, and what syncs.
- Non-users' phone numbers for splits still wait for the legal check (#25, #43).
- **Bank requests (built, #85):** the backend stores the typed bank name (2-80 characters) and its lower-cased key with the account id. Deleted with the account (§6, "Deleted").
- **Bank request sample (#231):** `POST /v1/bank-requests` also accepts `sample` (at most 500 characters): one bank message the user pasted, masked on the phone. No sender code is sent. The server refuses it (400 `invalid_request`) if it has a digit other than `0`, an `@`, a control character or a link (`http`, `www`, `://`, or a dot, including `。` and similar, followed by a letter with no space: the phone always writes that space). This is a second check, not the masking: it cannot spot a name or other words, which only the phone's allow list removes (a listed word that is also a name is kept only in its banking sense). Never logged. Set to null 180 days after the request (hourly `files-purge` job); the request stays. **The app side is behind the `FINCY_BANK_SAMPLE` build flag, off by default.** Do not turn it on before: the privacy policy says it, the Play Data safety form declares it, and the owner has agreed (`GOOGLE_PLAY_COMPLIANCE.md` §2.4).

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
6. **Retention of kept rows (legal):** how long to keep `store_purchases`, `entitlement_events`, `store_notifications` metadata and the sign-in and security logs after an account is deleted. The code keeps them with no end date today (§6 "Account deletion policy").
7. **DPDP erasure versus append-only `entitlement_events` (legal):** the table holds only ids and states and has no update or delete path for the app, but it still links a deleted user's id to purchase events. Decide whether that satisfies an erasure request or the rows must be anonymised or purged after a fixed period.
8. **Truecaller error codes:** the backend parses Truecaller's user-info format from the docs only, and the app treats error code 2 as "user declined" (cancel) without a device check. Verify both on a real device and account before release, plus the `getBackgroundMode` setting the SDK README asks for in `MainActivity` (not applied).
9. **Relink for a changed Firebase uid with the same phone:** such a sign-in is a permanent `409 identity_conflict` today (no automatic merge). A support or relink path is needed before launch.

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
