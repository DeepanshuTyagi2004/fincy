# App Milestone 2 (New Screens + Real Services) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build every new prototype screen in the Flutter app and the real backend services behind them (accounts, purchases, splits, referrals, registry).

**Architecture:** Backend = Express 5 modular monolith with MikroORM/PostgreSQL, pg-boss jobs, `/v1` API (contract in §API below). App = Flutter + Riverpod + GoRouter, new shared widgets (Orb, Rings…), feature folders per area, typed API client with rotating sessions, Firebase Auth + Truecaller for sign-in, `in_app_purchase` with server verification. Work runs as parallel workstreams in separate git worktrees; Wave A builds foundations, Wave B builds features against them.

**Tech Stack:** Flutter 3.41 / Dart 3.11, flutter_riverpod 3, go_router 17, drift; firebase_core, firebase_auth, google_sign_in, sign_in_with_apple, truecaller_sdk, local_auth, in_app_purchase, flutter_secure_storage, http. Node 22, Express 5, TypeScript 6, zod 4, @mikro-orm/postgresql, firebase-admin, googleapis (androidpublisher), @apple/app-store-server-library, jose, pg-boss, rate-limiter-flexible, Vitest + Supertest, Docker Compose (postgres:16, Firebase Auth emulator).

**Spec:** `docs/superpowers/specs/2026-12-06-app-milestone-2-real-services-design.md` (read in full). Also `docs/SECURITY.md`, `docs/CODING_RULES.md`, `docs/UI_RULES.md`, the prototype (`docs/design/fincy-theme/prototype.html`, README, stills).

## Global Constraints

- Both platforms for every feature; no emulator/device runs; tests only (CODING_RULES §2, §4).
- 100% line coverage: Flutter `lib/` (`mobile/tool/check_coverage.dart`), engine, and backend TypeScript (new gate in Wave A). Real PostgreSQL in backend tests.
- Flutter UI: tokens only (`no_raw_style_test`), shared widgets first, l10n strings in `app_en.arb`, dark + light, reduced motion, text scale 200%, 320 dp width (UI_RULES §5).
- Money: integer paise end to end; `−₹486` spent plain, `+₹` received teal; IST display, UTC storage.
- Backend: zod `.strict()` DTOs, body ≤100 KB, object-level authz by `user_id` in the data layer, generic errors with correlation id, rate limits on `/v1/auth/*` (5/min/IP, 10/hour/phone), `/v1/purchases/*` (10/min/user); no OTP, token, purchase token or SMS in logs (hash if needed).
- Products: `premium_monthly` ₹99 (9900 paise), `premium_yearly` ₹799 (79900 paise), 7-day trial (#78).
- Split limit (#65): Free — splits 1-3/day save; 4-5 need a countdown ticket ≥10 s old; 6+ → 402 `split_limit`; Premium unlimited. Day = IST calendar day.
- Referral (#72): code per user; redeeming on a new account grants both users a 30-day `referral` entitlement, once per new account.
- Registry (#20, #24): opt-in; general categories only (`food, groceries, transport, fuel, shopping, rent, utilities, subscriptions, entertainment, travel, personal_transfer, other`); suggestions only at ≥5 distinct users, top 5 with share.
- No living layer (#76). Existing 10 screens keep layout/components (#71).
- Branch `feat/app-milestone-2`; workstreams commit on `ms2/<id>` branches in `.worktrees/<id>`; commit messages end with a blank line then `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Check current library APIs (Context7 or official docs) before using a library; pin versions.

## API contract (v1, JSON, all authenticated with `Authorization: Bearer <access>` unless marked public)

| Method + path | Request | Response |
|---|---|---|
| POST /v1/auth/firebase (public) | `{ idToken, deviceId, devicePlatform: 'android'\|'ios', referralCode? }` | `{ accessToken, refreshToken, expiresIn: 900, user: User, isNew }` |
| POST /v1/auth/truecaller (public) | `{ authorizationCode, codeVerifier, deviceId, devicePlatform, referralCode? }` | same as above |
| POST /v1/auth/refresh (public) | `{ refreshToken, deviceId }` | `{ accessToken, refreshToken, expiresIn }` (401 `refresh_reused` revokes family) |
| POST /v1/auth/logout | `{ refreshToken }` | 204 |
| GET /v1/me | – | `User` |
| PATCH /v1/me | `{ name?, email?, orbHue?, language? }` | `User` |
| DELETE /v1/me | `{ recentIdToken }` (≤5 min old) | 204 |
| GET /v1/entitlements | – | `{ premium: boolean, source: 'store'\|'referral'\|null, expiresAt, state }` |
| POST /v1/entitlements/token | `{ deviceId }` | `{ token, expiresAt }` (Ed25519 JWS, 24 h) |
| POST /v1/purchases/google | `{ productId, purchaseToken }` | `Entitlements` |
| POST /v1/purchases/apple | `{ signedTransactionInfo }` | `Entitlements` |
| POST /v1/webhooks/google-rtdn (public, OIDC) | Pub/Sub push | 204 |
| POST /v1/webhooks/apple (public, JWS) | App Store Server Notification V2 | 204 |
| GET /v1/groups | – | `Group[]` |
| POST /v1/groups | `{ name, memberUserIds[] }` | `Group` |
| GET /v1/groups/:id | – | `GroupDetail` (members, expenses, balances) |
| POST /v1/splits/ticket | – | `{ ticket, issuedAt, splitsToday }` |
| POST /v1/splits | `{ groupId?, paise, note?, payerUserId, shares: [{ userId, paise }], ticket? }` | `Split` or 402 `{ error: 'split_limit', splitsToday }` or 409 `{ error: 'countdown_required', splitsToday }` |
| GET /v1/balances | – | `[{ userId, name, orbHue, netPaise }]` |
| POST /v1/settlements | `{ withUserId, paise, direction: 'paid'\|'received' }` | `Settlement` |
| GET /v1/referrals/me | – | `{ code, joined, freeMonthsEarned }` |
| POST /v1/registry/votes | `{ upiHash, category }` | 204 (403 if not opted in; 400 for non-general category) |
| GET /v1/registry/:upiHash | – | `{ total, top: [{ category, share }] }` or `{ total }` when <5 |
| PATCH /v1/me/registry-opt-in | `{ optIn: boolean }` | `User` |

`User = { id, phone (masked), name, email?, orbHue, language, registryOptIn, createdAt }`.

## Review Focus

1. **Refresh token reuse / parallel refresh from two app requests:** reuse revokes the family; the app serialises refresh so one 401 burst does one refresh. Tests in B2 and M0.
2. **Split limit at day boundary and races:** two concurrent split posts at count 2/3/5 never exceed the limit; IST midnight resets. Test in B4.
3. **Purchase verified twice / webhook out of order:** idempotent on `platform+store_purchase_id`; RTDN after verify doesn't downgrade. Test in B3.
4. **Signed out mid-flow / token expiry on a screen:** app returns to sign-in without losing the local ledger; no crash. Test in M0/M2.
5. **Offline premium:** cached entitlement token valid 72 h grace; expired → Free gating, not a crash. Test in M6.

---

## Wave A (foundations, 4 parallel workstreams)

### Task A1: Backend foundation
**Files:** `backend/src/db/*` (MikroORM config, base entity, migrations dir), `backend/src/http/*` (v1 router, correlation id, rate limiter, error mapping, auth guard stub reading `req.user`), `backend/src/jobs/*` (pg-boss boot), `docker-compose.yml` (postgres:16, firebase auth emulator), `backend/vitest.config.ts` (coverage 100% thresholds), `backend/test/support/*` (test DB setup/teardown per file, app factory), `.github/workflows/ci.yml` (backend job: postgres service, coverage), `backend/.env.example`.
**Produces:** `createApp({ orm, config })`, `requireAuth` middleware (verifies our Ed25519 access JWT; sets `req.userId`), `rateLimit(key, points, durationSec)`, `orm.em.fork()` per request, `testDb()` helper, migration test helper, `config` keys (`DATABASE_URL`, `JWT_PRIVATE_KEY`, `JWT_PUBLIC_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_AUTH_EMULATOR_HOST`, `GOOGLE_PLAY_*`, `APPLE_*`, `TRUECALLER_*`, `REGISTRY_SALT`).
- [ ] Failing tests: migration runs up/down on an empty DB; `/v1/health` 200 with correlation id header; rate limiter returns 429 after N; requireAuth rejects missing/invalid token with generic 401.
- [ ] Implement; `npm test` green with coverage 100%; commit.

### Task A2: Mobile infrastructure
**Files:** `mobile/lib/app/api/*` (ApiClient, ApiException, session store, refresh serialisation, device id), `mobile/lib/app/auth/*` (AuthState notifier, router redirect rules), `mobile/lib/app/router.dart` (new top-level routes registered as placeholders for Wave B: `/signin`, `/otp`, `/name`, `/swipes`, `/sms`, `/shortcuts`, `/notif`, `/import`, `/lock`, `/profile`, `/profile/edit`, `/banks`, `/settings`, `/settings/*`, `/year`, `/milestones`, `/rules`, `/invite`, `/upi`, `/language`, `/help`, `/transactions`, `/inbox`, `/group/:id`, `/person/:id`, `/settle/:id`, `/paywall`, `/trends`, `/recurring`, `/budget/new`), `mobile/test/support/fake_api.dart`, pubspec deps.
**Produces:** `apiClientProvider`, `authStateProvider` (`signedOut | onboarding(step) | locked | ready`), `entitlementProvider` stub, route paths as constants in `app/routes.dart`.
- [ ] Failing tests: refresh on 401 retries once; two parallel 401s → one refresh; refresh reuse → signed out; redirect: signedOut → /signin, ready → /home.
- [ ] Implement; flutter test + coverage gate green; commit.

### Task A3: Shared widgets (design system)
**Files:** `mobile/lib/widgets/orb.dart` (+ `shaders/orb.frag`, registered in pubspec), `rings.dart`, `dot_arc.dart`, `dot_digits.dart`, `locked_card.dart`, `full_screen_gate.dart`, `fincy_flight.dart`, tokens additions in `app/theme/` (orb hues, ring tokens), tests per widget.
**Produces:** `Orb(id, size, state, label)` with 8 hues seeded from id (prototype §4.2 values), states calm/pay/over/payday/premium (no ambient layer); `Rings(size, ringCount, center, satellites)`; `Satellite(child, label, value)`; `DotArc(total, lit, teal)`; `DotDigits(text)`; `LockedCard(title, benefit, onUnlock, preview)`; `FullScreenGate(child)`; `FincyFlight.tag(id)` Hero helper.
- [ ] Failing widget tests (structure, reduced motion = no ticker running, light/dark tokens, semantics labels); implement; gate green; commit.

### Task A4: Engine additions
**Files:** `mobile/packages/fincy_engine/lib/src/budgets/*`, `recurring/*`, `rules/*`, drift tables + migration, facade methods, tests.
**Produces:** `FincyEngine.budgets()` / `setBudget({category?, monthlyPaise})` / `budgetUsage(month)`; `recurring()` (payee seen ≥3 distinct months, amount within ±10%); `rules()` / `upsertRule` / `removeRule` (user corrections as authoritative rules).
- [ ] Failing tests incl. migration; implement; engine coverage 100%; commit.

## Wave B (features, 10 parallel workstreams; start after Wave A merges)

### Task B1: Auth + profile + devices (backend)
`POST /v1/auth/firebase|truecaller|refresh|logout`, `GET/PATCH/DELETE /v1/me`, `PATCH /v1/me/registry-opt-in`; users, devices, refresh_tokens (family, rotation, reuse revoke), new-device SIM-change rule (spec §7). Tests with Firebase Auth emulator tokens; Truecaller HTTP via recorded fixtures.

### Task B2: Billing + entitlements (backend)
SECURITY §4 tables and endpoints, Google verify (androidpublisher), Apple verify (app-store-server-library), webhooks (OIDC / JWS), entitlement token, reconcile job (pg-boss), referral grant entitlement source. Fixtures for store responses.

### Task B3: Splits + limit + referrals (backend)
Groups, members (users only), splits, shares, settlements, balances, ticket + limit enforcement (Review Focus #2: transaction + row lock on the per-user daily counter), referral codes and redeem.

### Task B4: Registry (backend)
Votes and suggestions per contract; salted hash only; ≥5 distinct users; general categories only; opt-in enforced.

### Task B5: First run + lock (app)
Sign-in (Truecaller, phone with SIM hint + Firebase OTP auto-read, Google, Apple on iOS), OTP, name, swipes, SMS (existing disclosure flow), Shortcuts (iOS), notifications, import, failure states; app lock (`local_auth` + PIN in secure storage). Rings design from stills 11-16.

### Task B6: Profile, pages, settings (app)
Orbit profile scroll (stills 17), edit profile, banks, 7 pages (year, milestones, rules via engine rules, invite via `/v1/referrals/me`, upi, language, help), settings + sub-pages (theme System/Dark/Light/Auto, notifications, privacy incl. registry opt-in, categories, plan, statement import, export, sign out, delete account via step-up).

### Task B7: Transactions, inbox, ripple, clock (app)
All transactions + search/filters (Free history 3 months), notifications inbox, the money ripple (one state stream updates Home recent, week, Insights, Budgets, inbox, orb pulse), Auto theme + greeting; wire Home dead controls (avatar, search, bell, See all).

### Task B8: Splits UI (app)
Splits tab (groups, people, balances from API), group, person, settle full screen (record payments; UPI intent opens the user's UPI app), More sheet, split creation through `/v1/splits` with countdown and block full screens (#75) driven by the server responses.

### Task B9: Premium UI + purchases (app)
Paywall (prices from store, fallback ₹99/₹799), locked cards, existing-screen gating by behaviour (#70), Trends, Recurring (engine), `in_app_purchase` flow → `/v1/purchases/*` → entitlements + token cache (72 h offline grace), restore.

### Task B10: Budgets (app)
Budgets tab real (overall + category budgets from engine, gauge, rows), new-budget page (full screen), Free: overall only, category/goal → paywall.

Each Wave B task: failing tests first (widget/feature tests with `fake_api.dart` for app; Supertest + Postgres for backend), implement, both themes, l10n, coverage gate green, commit on its `ms2/<id>` branch.

## Wave C: integration and docs
- [ ] Merge all branches into `feat/app-milestone-2`, full `npm test` (mobile + engine + backend), `npm run analyze`, `npm run typecheck`.
- [ ] Docs: ARCHITECTURE (§2 current state, §11 backend: modules, pg-boss, rate limiting, schema), SECURITY §6/§11 for #78, STATUS, README run instructions (Docker Compose, emulator, env), `.env.example`, owner-provided list (spec §10).
- [ ] Final whole-branch review (Opus), one fix wave, PR, merge.
