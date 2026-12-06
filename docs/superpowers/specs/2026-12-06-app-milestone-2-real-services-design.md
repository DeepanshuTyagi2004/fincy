# App milestone 2: new screens with real services — design

**Date:** 2026-12-06
**Decisions:** #63-#68, #70, #72-#78 (sign-in first, sign-in methods, free tier and split limit, premium list, orbs, existing-screen gating, referral reward, money personality, Orbit · Rings, full screens, no living layer, real services, AWS Mumbai + Firebase Auth + prices)
**Reference:** the prototype `docs/design/fincy-theme/prototype.html` (stills `docs/design/fincy-theme/screens/`, 34 per theme) and its README / MOTION.md. The prototype's living layer is not built (#76).
**Mode:** owner asked Claude to proceed autonomously; calls Claude made are marked *(call)* and listed in §11.

## 1. Intent

Turn the approved prototype into the real app: every new screen in Flutter on Android and iOS, backed by a real backend for accounts, purchases, splits and the shared category registry. Deployment is out of scope; everything runs locally (Docker Compose) and in CI.

## 2. Goals, non-goals, anti-goals

**Goals**
- Flutter: all prototype screens beyond milestone 1 — first run (sign-in, OTP, name, swipes, SMS/Shortcuts, notifications, import, failures), app lock, Orbit profile + 7 pages, edit profile, banks, settings + sub-pages, statement import, sign out, delete account, all transactions + search, notifications inbox, Splits tab (groups, people), group, person, settle up, More sheet, split-limit countdown and block, paywall, locked cards, Trends, Recurring, Budgets tab with overall/category budgets and new-budget page, payment ripple across screens, orb flights, Auto theme and greeting.
- Backend: accounts and sessions (Firebase ID token and Truecaller verification), devices, profile; purchases and entitlements (Play Billing, App Store) with webhooks and entitlement tokens; splits, groups, settlements, daily split limit; referrals; shared UPI-ID category registry; all under `SECURITY.md`.
- Tests at the project's bar: 100% line coverage for Flutter `lib/`, engine and backend TypeScript; integration tests against a real PostgreSQL in Docker/CI.

**Non-goals**
- Deployment, AWS infrastructure, secrets manager wiring (env vars locally).
- Live SMS receiver, iOS Shortcuts App Intent ingestion (separate milestones), investments, Account Aggregator.
- The ambient living layer (#76).
- Real store listings, real Firebase / Play / Apple / Truecaller credentials: code is real; credentials come from env/config files the owner provides (§10). Local runs use the Firebase Auth emulator and store sandbox modes where possible.

**Anti-goals**
- Changing the 10 existing screens' layout or components (#71 still holds for them, minus the living layer).
- Any premium or money decision made on the phone (#51): the backend decides entitlements and the daily split count.
- Storing non-users' phone numbers on the server before the DPDP legal check (#25): non-user split members stay on the inviter's device until they join *(call, per ARCHITECTURE §13 item 13)*.
- Raw SMS or OTP in any log or database.

## 3. Constraints

- Flutter rules: `UI_RULES.md` (tokens only — `no_raw_style_test`; shared widgets; edge cases; both themes; reduced motion), `CODING_RULES.md` (both platforms; 100% coverage; no device runs), l10n via ARB.
- Backend rules: `CODING_RULES.md` §3-§4 (PostgreSQL + MikroORM with migrations and a test per migration; integer paise; UTC; 100% coverage; real test DB), `SECURITY.md` §2-§9 (fail closed for paid; object-level authz in the data layer; zod `.strict()`; body 100 KB; rate limits; generic errors + correlation id; webhooks authenticated and idempotent; no secrets in repo; log hygiene).
- Prototype fidelity: composition and content, not pixels; Rings design (#74); full screens over sheets (#75).

## 4. Architecture

### 4.1 Backend (modular monolith, `backend/src/modules/*`)
- **db**: MikroORM (PostgreSQL), migrations, entity per table, test DB per run (Docker Compose `postgres:16`; CI service container).
- **http**: `/v1` router, zod DTOs, correlation id, generic errors, rate limiting *(call: `rate-limiter-flexible` backed by PostgreSQL; Redis deferred until deployment)*.
- **jobs** *(call: `pg-boss` on PostgreSQL as the job queue — resolves ARCHITECTURE §11's open queue choice without adding Redis)*: store notification processing, daily reconcile, entitlement expiry.
- **auth**: `POST /v1/auth/firebase` (verify Firebase ID token with `firebase-admin`, phone number claim → user), `POST /v1/auth/truecaller` (verify Truecaller token server-side), `POST /v1/auth/refresh` (rotating single-use refresh, family revoke on reuse), `POST /v1/auth/logout`, `DELETE /v1/me` (step-up: fresh Firebase token within 5 min). Access token 15 min (JWT, Ed25519), refresh 30 days device-bound (SECURITY §6). Devices table.
- **profile**: `GET/PATCH /v1/me` (name, email, orb hue, language), money personality is computed on the phone from the local ledger *(call: no ledger data leaves the phone; the label is derived on device)*.
- **billing**: SECURITY §4 exactly — `store_purchases`, `entitlements`, `store_notifications`, `entitlement_events` (append-only), `POST /v1/purchases/google|apple`, `GET /v1/entitlements`, `POST /v1/entitlements/token` (Ed25519, 24 h, 72 h offline grace), `POST /v1/webhooks/google-rtdn` (OIDC), `POST /v1/webhooks/apple` (JWS), reconcile job. Products: `premium_monthly` ₹99, `premium_yearly` ₹799, 7-day trial (#78).
- **splits**: groups, members (Fincy users only on the server), expenses, shares, settlements (record only; Fincy never moves money), balances; `POST /v1/splits` enforces the daily limit (#65): count today's splits per user in IST; 1-3 allowed; 4-5 require a `waited: true` flag the server accepts only if the client received a countdown ticket ≥10 s earlier (`POST /v1/splits/ticket`); 6+ → 402 `split_limit` unless Premium.
- **referrals**: invite codes per user (`AARAV7` style), `POST /v1/referrals/redeem` on sign-up; both users get a 30-day Premium grant entitlement (#72), once per new account.
- **registry**: opt-in contributions `POST /v1/registry/votes` (salted SHA-256 of the UPI ID, general category only), `GET /v1/registry/:hash` returns top-5 shares only when ≥5 distinct users (#24), sensitive categories never accepted (#20).

### 4.2 Flutter (`mobile/lib`)
- **app/api**: typed API client (http + JSON), session store (access/refresh in secure storage), refresh-on-401, device id.
- **app/auth**: Firebase Auth (phone with Android auto-read and SIM hint, Google, Apple on iOS), Truecaller SDK, sign-in state provider, router redirect (signed out → sign-in; signed in but not onboarded → onboarding steps; locked → app lock).
- **widgets** (new shared): `Orb` (fragment shader + glass skin, hue seeding, states; reduced motion = still frame; fallback gradient), `Rings` (rings, travelling node, satellites), `DotArc`, `DotDigits` (on existing `DotMatrix`), `LockedCard`, `FullScreenGate`, `FincyFlight` (Hero-based orb flights).
- **features**: `auth/` (sign-in, OTP, name, swipes, SMS, Shortcuts, notifications, import, failures), `lock/`, `profile/` (orbit scroll, edit, banks, 7 pages), `settings/` (+ sub-pages, statement import, sign out, delete), `transactions/` (all, search, filters), `inbox/`, `splits/` (tab, group, person, settle, More), `premium/` (paywall, gates, Trends, Recurring, purchase via `in_app_purchase` + backend verify, entitlement cache), `budgets/` (tab + new-budget page; overall and per-category budgets stored in the engine ledger), app-level `ripple` (one money-state stream drives Home, week, Insights, Budgets, inbox, all transactions, orb pulse) and `clock` (Auto theme, greeting).
- **engine**: budgets table + monthly usage queries; recurring detection (same payee ≥3 months at stable amount ±10%) *(call)*; categories/rules tables for "Categories & rules" (user corrections already authoritative #5).
- **native**: Truecaller SDK setup (Android and iOS), Firebase config placeholders, `local_auth` for app lock, notification permission.

## 5. Screens (built from the prototype)

Every screen listed in the prototype README 11-34 plus Budgets tab; composition and content from the stills; Rings primitives everywhere the prototype uses them; existing 10 screens unchanged except where the prototype wired their dead controls (avatar → profile, search, bell, See all, View all, Budgets +, group rows, New group, Transaction More/Change category) and orbs replacing letter avatars.

## 6. Data flows

Sign-in: Firebase/Truecaller → backend `/v1/auth/*` → session → `GET /v1/me` → onboarding state. Purchase: store → app → `POST /v1/purchases/*` → entitlement → token cached → UI unlocks. Split save: app → `POST /v1/splits` (limit enforced) → balances. Registry: opt-in only; votes on user correction; suggestions on categorise.

## 7. Security

Exactly `SECURITY.md`; update its §6 and §11 for #78 (Firebase verifies phone OTP: Firebase enforces OTP attempts and send limits; backend adds per-number/device/IP limits on `/v1/auth/*` and records SIM-change risk: a new device sign-in for an existing phone number requires re-verification of the previous device's session and notifies it *(call)*).

## 8. Testing

Backend: Vitest + Supertest against PostgreSQL (Docker), Firebase Auth emulator for ID tokens, fakes only at the outer edge (store APIs, Truecaller HTTP) via recorded responses; 100% coverage gate added to CI with a Postgres service. Flutter: widget/feature tests with fake API (`support/fake_api.dart`), 100% gate; Pigeon/native unit tests where native code changes. Engine: 100% gate.

## 9. Delivery

One branch `feat/app-milestone-2`, one PR at the end (#58). Built by parallel agents in separate worktrees (owner asked for 8+), integrated by the controller, reviewed per workstream and as a whole branch.

## 10. Owner-provided before a real device run (not blocking the build)

Firebase project (`google-services.json`, `GoogleService-Info.plist`, service account for `firebase-admin`), Play Console app + service account JSON + RTDN Pub/Sub, App Store Connect app + `.p8` key + issuer id, Truecaller partner key (and its Play compliance check, #64), Apple Sign in capability. Placeholders and `.env.example` entries for each.

## 11. Calls made by Claude (autonomous)

pg-boss for jobs; PostgreSQL-backed rate limiting (Redis deferred); non-user split members stay on device; money personality computed on device; recurring rule (≥3 months, ±10%); split-limit countdown ticket enforced server-side; SIM-change handling on new-device sign-in; referral reward as a 30-day Premium grant per new account.

Rulings made while building (2026-12-06):

- Added a users and devices foundation task (B0) before auth, billing, splits and registry, because all of them reference the users table.
- No automatic account merge: a Firebase uid and phone that point at different users give `409 identity_conflict`; a relink path is deferred.
- Referral failures never fail sign-up (the redeem call is wrapped and logged).
- Registry keys are stored as an HMAC with a server-only `REGISTRY_PEPPER`; reads and writes both need opt-in; a result needs 5 opted-in voters, and below that the answer is `{ total: 0 }`.
- Settlements may carry an optional group id (nullable `settlements.group_id`); group views net them, `/v1/balances` nets all.
- Group invite and join by code (8 characters, 7 days, 20 uses, 50 members) was added as a follow-up task, because the first splits design had no way to add Fincy people to a group.
- Entitlements are one row per user per source; webhooks are processed inline with the stored payload (purged after 30 days) rather than through a queue.
- A purchase must carry the account link (user id); one without it is unclaimable.
- `STORE_ALLOW_SANDBOX` is rejected in production; the entitlement token expires no later than `valid_until`; revocation is sticky unless a newer store event time says access is back.
- Account deletion: explicit per-module cleanup; split history anonymised and kept; store purchases and the append-only entitlement events kept; retention is left to the owner and legal.
- Reconcile and webhooks never touch a deleted user's entitlements.
- Offline premium grace is 72 hours against a high-water time raised only by backend times; sign-out clears the cached token.
- One app-wide category set: the contract's 12 general categories in `lib/app/categories.dart`.
- Pending (non-user) split people stay on the device, keyed per user, and are wiped on explicit sign-out, delete and fresh install, but not on a forced 401 sign-out.
- Settling with UPI records the settlement only after the user confirms "Did you pay?"; the UPI link requires a valid payee VPA.
- Change category from a transaction writes an engine rule.
- A phone that cannot check the app lock stays locked instead of opening; the lock also triggers on a set-back clock.
- The app lock uses the device credential (biometric or PIN) through `local_auth`; there is no separate in-app PIN.
- The in-app inbox is in memory and the new-device security notice has no delivery channel; both wait for a push and inbox milestone.
- Home header gained the orb avatar, search and bell per the prototype; ripple fires only for entries newer than 10 minutes (a backfill is silent).
- Theme Auto switches by IST hour (light 06:00-17:59).
- `FincyEngine.wipe()` was added for sign-out and delete; the contract check runs hermetically under a file lock.
