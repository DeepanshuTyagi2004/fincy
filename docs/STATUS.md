# Fincy — Status

The handoff between sessions. Read it at the start of every session. Update it before the session ends.

**Last updated:** 2026-12-06

## Phase

Phase 0 (architecture) was approved on 2026-11-09. The engine foundation, the app shell and the Android SMS history import are built (milestone 1, merged into `main` on 2026-12-06). Live SMS ingestion, iOS ingestion, budgets and splits have not started.

## Built

- `mobile/`, app milestone 1 (2026-12-06, #53-#56): design tokens and Geist theme, shared widgets, GoRouter shell with floating nav, live Home (hero, week, recent) and transaction detail from the engine, Insights/Budgets/Splits as honest placeholders, encrypted ledger (SQLite3MultipleCiphers, key in flutter_secure_storage), onboarding with SMS disclosure, history import (backfill newest first, catch-up on every open, resume), permission-missing states, debug-only sample loader. Android native: Pigeon contract with fingerprint check, `IngestGate`, `InboxReader`, permission resolver. Package `com.fincy.fincy`. 100% app coverage gate and Gradle unit tests run in CI.
- `backend/`: Express 5 + TypeScript scaffold: zod env config, `GET /health`, 404 and error handlers, Vitest + Supertest tests. No database.
- `mobile/packages/fincy_engine`: pure-Dart engine foundation (money, IST time, parser for HDFC, SBI, ICICI and Axis, Drift store, event identity, reference reconciliation, `FincyEngine` facade) with a 100% coverage gate.
- `.github/workflows/ci.yml`: engine, mobile (analyze, contract check, coverage gate, Gradle unit tests) and backend checks.
- `docs/`: overview, architecture, decision log, coding rules, security rules (`SECURITY.md`: payments HLD/LLD, premium protection, auth, API, app hardening, DPDP/CERT-In), Google Play compliance, checklists, footshots, this file.
- `docs/design/fincy-theme/` (2026-12-06, #63-#70): prototype missing screens and living glass orbs: sign-in, OTP, swipes, SMS, import, lock, profile, settings, all transactions, notifications, group, person, settle, split-limit countdown and block, paywall, locked teasers; orbs replace letter avatars on existing screens with the design unchanged (legacy proof: identical under CPU raster; under SwiftShader light stills differ ≤2/255 in one nav-shadow strip); 27 stills per theme (shader orb, SwiftShader), two boards per theme, self-test 131 checks. Earlier theme work in the same folder: always-available + chooser and 3-step split sheet (#41-#43), light theme (#44, #49), Insights dot pies (#47, #50), `MOTION.md` rules, tokens, Geist font.
- `docs/design/INSPIRATION.md`: 24 Dribbble reference shots (12 dark, 12 light) with links and patterns. Images are local only in `docs/design/inspiration/` (git-ignored, third-party copyright).
- Root `package.json` with convenience scripts (`mobile`, `backend`, `analyze`, `typecheck`, `test`).

## In progress

Nothing is half done. Branch `feat/prototype-missing-screens` (prototype missing screens and orbs) awaits final review and a PR. App milestone 1 is merged into `main` (design `docs/superpowers/specs/2026-12-06-app-shell-and-sms-history-design.md`).

Known gaps from review (deferred, small): cancelling an import takes up to one page; a re-import inflates the non-financial counter; the debug ARB strings ship in release (harmless labels); a ContentResolver cursor without `LIMIT` may materialise a window of rows on some providers (performance only).

## Next up

Candidates. The order is not agreed. Confirm with the owner before starting one.

Prototype design gaps left open (also in `docs/design/fincy-theme/README.md` "Still open"): Recurring and Bank accounts empty states, OTP expired, the dot-matrix loading shimmer, a notifications empty state (unreachable in the prototype).

Follow-ups from the milestone 1 follow-up review:

- Before iOS ingestion: a transient Keychain read error makes `bootstrap` create a new key and set the old ledger aside (#60). On Android the ledger is rebuilt from SMS; on iOS it is not, so revisit (retry or distinguish "missing" from "unreadable") before iOS holds data that cannot be rebuilt.
- Each catch-up re-reads up to 50 stored messages (#59), so `ingest_stats` and `ImportDone` counts include them as duplicates. Nothing user-facing shows these counts today; fix before showing them.

Candidates:

- Build the new prototype screens (sign-in, profile, settings, paywall, split limit and the rest) in the app, as a later milestone.
- Live SMS: `SmsReceiver`, `PendingQueue`, drain workers and the headless engine host (ARCHITECTURE.md §4).
- iOS ingestion: Shortcuts automation plus App Intent and statement import (`IOS_INGESTION.md`).
- Budgets and splits: data model, engine support and real screens (the placeholders are honest today, #54). Splits need the contacts compliance work first.
- Classification and categories in the engine.
- Choose the backend job queue (ARCHITECTURE.md §11). The ORM is MikroORM (`DECISIONS.md` #28).
- Design shared expenses and splitting in ARCHITECTURE.md. Not covered by Phase 0.
- Resolve the open questions in ARCHITECTURE.md §13 that block engine work.

## Waiting on owner

Proposals and questions that need an owner decision. Once decided, move the result to `DECISIONS.md` and remove it here.

- **Real prices** for Premium: the prototype shows placeholders ₹99 a month and ₹799 a year.
- **Truecaller SDK:** Play compliance check and a privacy-policy entry before it ships (#64).
- **Prototype behaviours chosen during the build, please confirm:** "Open settings" on SMS denied returns as if allowed; skipping SMS skips the import; Free Insights "View all" opens the paywall directly (#70).
- **Owner review of the new screens** (stills 11-27 and the clickable prototype).
- **Run the app on the Android emulator** with the "Fincy (Android emulator)" launch config (Run and Debug; start the emulator first). Check the real SMS permission prompt, the history import and the catch-up on resume. None of this is tested on a device yet.
- **Build iOS once on a Mac with Xcode:** `ContractHost.swift` (`excludeFromBackup`, #60) was written without Xcode and has never been compiled.
- **Chooser layout refinement:** the final review moved Split and Add expense inside the chooser card as its bottom row (the spec sketch had them under the card). Keep it or move them back.
- **Before splits ship:** the contacts permission must be covered in `GOOGLE_PLAY_COMPLIANCE.md` and the iOS privacy details (#43).
- The order of the "Next up" items.
- **Security open items** (`SECURITY.md` §11): sign-in method; India user choice billing; which features are premium; hosting provider and region.
- **Play Financial features declaration:** which category to select in Play Console. Fincy offers no loans; the candidates are "doesn't provide any financial features", "Other" or "Financial advice" (if the analytics count as advice). See `GOOGLE_PLAY_COMPLIANCE.md` §2.7.
- **Legal check (DPDP Act 2023):** may the backend store the phone number of a person who has not joined Fincy, for splits? If not, people must join first (`DECISIONS.md` #25). Get legal advice before building splits with non-users.
- **Deferred (decide when scheduled, `DECISIONS.md` #23):** on-screen popups over other apps (need `SYSTEM_ALERT_WINDOW`, restricted by Google Play); investment tracking data sources.

## Session log

Newest first. One entry per session: date, what changed, what is left open. Keep about the last 10 entries and delete older ones once git history holds them.

- **2026-12-06:** Prototype missing screens and living glass orbs on `feat/prototype-missing-screens` (spec `docs/superpowers/specs/2026-12-06-missing-screens-and-orbs-design.md`, decisions #63-#70): 17 new screens, orbs with calm, pay, over and payday states, flow layer, free-tier split limit with countdown and block, paywall with placeholder prices. Stills 11-27 and a second board per theme rendered; self-test 131 passed after the final review fixes (paywall prices above the fold, group-only save not gated, group Add expense opens the split sheet, settle updates Splits totals); legacy-avatar proof: dark identical, light within 2/255 in one nav-shadow strip under SwiftShader, identical under CPU raster (`--disable-gpu`). Open: PR; owner review; items under Waiting on owner.
- **2026-12-06:** Milestone 1 follow-ups (#59, #60): Home banner with Try again when catch-up fails and the ledger has rows; catch-up re-reads the last 50 ids and inbox dedup is (inbox id, received time); `resetOnError` off and a key read error takes the lost-key path; iOS ledger excluded from iCloud backup (`excludeFromBackup`, Swift unbuilt, no Xcode here); CI actions pinned by SHA. Open: check the iOS change on a Mac build.
- **2026-12-06:** Final whole-branch review fixes for milestone 1: the clock (`nowProvider`) refreshes on resume and at IST midnight; `startApp` returns a `StartupErrorApp` with Try again instead of hanging on the splash; the native gate fails a read with `gate-not-applied` until it has a policy; Java regexes use Unicode classes like Dart; ledger recovery moves SQLite side files and prunes older `unreadable-*` sets; Welcome copy no longer says everything stays on the phone; CI got read-only permissions and a Gradle cache. Open: PR and merge; emulator run; the items added under Next up.
- **2026-12-06:** Built app milestone 1 on `feat/app-shell` with subagent-driven tasks: encrypted Drift ledger and history backfill/catch-up engine, tokens and theme, shared widgets, app shell and screens, debug sample loader, Android Pigeon contract with `IngestGate` and `InboxReader`, onboarding with the SMS disclosure and import controller, then CI (`gen_contract --check`, app coverage gate, Gradle unit tests on Java 17) and docs. Review fixes included strict-grammar inbox query, family-provider retry, key kept out of exception text. Decisions #53-#56. Open: PR review; emulator run (see Waiting on owner); the deferred minors under "In progress".
- **2026-12-06:** Owner set the security rules: payment checks only on the backend (#51) and premium protection as a mix of server-backed premium and hardened on-phone extras (#52). Wrote `docs/SECURITY.md` (threat model, payments HLD/LLD, entitlement tokens, Play Integrity and App Attest, auth, API, MASVS app rules, DPDP and CERT-In, operations) from store and law sources checked on 2026-12-06; added review checklist items and a pointer in `ARCHITECTURE.md` §11. Open: §11 owner items.
- **2026-12-06:** Owner picked option B from a comparison of Insights pie looks. Decision #50: dot rings outside each circle (two rows, ink, teal when selected), centred cluster, month total in the card header, detail row with change vs Nov. Prototype and self-test updated (61 checks); Insights stills and boards re-rendered, other stills unchanged. Open: owner review.
- **2026-12-06:** Owner asked for an always-available way to split and a better light mode. Decisions #41-#44 (chooser on +, start from found payments, past people plus contacts, bright glass with an ink hero), #45 (dot matrix stays after comparing capsule bars, Meter, Station board, Mint, Pulli and Paisa) #46 (Insights dot donut), #47 (Insights dot pies sized by share, supersedes #46) and #48 (light Home matches dark Home, superseded by #49: light Home keeps the dark layout in light colours, no dark band). Spec `docs/superpowers/specs/2026-12-05-split-entry-and-light-mode-design.md`, plan `docs/superpowers/plans/2026-12-05-split-entry-and-light-mode.md`, dot donut note `docs/superpowers/specs/2026-12-06-insights-dot-donut-design.md`. Built in the prototype with a self-test (60 checks), reviewed per task and as a whole branch; dark theme unchanged (pixel-checked). Open: owner review of the prototype and the chooser refinement; contacts compliance before splits ship.
- **2026-12-05:** Owner found the static mockups plain and asked for a Nexux-style home, glassmorphism, dot matrix and real transitions (#40). Replaced the mockups with a clickable prototype (`docs/design/fincy-theme/prototype.html`, also published privately as an artifact), wrote `MOTION.md`, re-rendered 8 screens per theme. All flows clicked through in Chrome with no script errors. Open: owner review; haptics and Flutter building blocks for motion.
- **2026-12-05:** Owner picked three references (Nexux, Ayesha, Tino) and a monochrome base with one teal accent (#39). Built Fincy's own theme draft in `docs/design/fincy-theme/`: Home, Insights, Budgets & savings, Split the bill and Categorise a UPI payment, in dark and light, with tokens checked for WCAG AA contrast. Open: owner review of the draft and the typeface (Geist proposed); states and edge-case designs.
- **2026-12-05:** Collected dark and light design references from Dribbble: 24 shots in `docs/design/inspiration/` (git-ignored, the repo is public and the images are third-party) and an index with links and patterns in `docs/design/INSPIRATION.md`. One Dribbble concept (Odama, shot 27277816) is named "Fincy - AI Finance Mobile App". Open: brand colour and typeface; check the Fincy name before the store listing.

- **2026-12-05:** Wrote `UI_RULES.md`: own design system on Material 3 (#35), tokens from day one, shared components, edge cases (safe areas, keyboard, text scale, small screens, states, accessibility) and widget-test coverage (#36). Engine PR opened: https://github.com/DeepanshuTyagi2004/fincy/pull/1. Owner approved both engine storage simplifications (#37, #38). Open: brand colour and typeface.
- **2026-12-05:** Built the engine foundation on `feat/engine-foundation`: money, IST time, parser with 4 banks, Drift store, event identity, reference reconciliation, facade, 100% coverage gate, CI workflow. Two deviations from §9 recorded there (facts as columns, no `v_ledger` yet). Open: CI workflow not yet run on GitHub; notifications, refunds, classification, decisions, sync, app wiring.
- **2026-12-05:** Checked iOS feasibility and wrote `IOS_INGESTION.md`: the Shortcuts Message automation plus an App Intent works (several shipping apps use it); one-tap setup is not possible; no SMS history on iOS; screened senders block it. Added iOS footshots. Owner accepted the 3-step (iOS 27+) and 5-step (iOS 17-26) setup; edge cases go into the iOS ingestion design (#34). Open: which piece to build first.
- **2026-12-05:** Wrote `CODING_RULES.md`: clean simple code with ponytail, every feature on both platforms, PostgreSQL by default with MongoDB only where needed, MikroORM, 100% feature-level coverage without test bloat. Android and iOS now launch together; iOS ingestion is a Shortcuts automation plus statement import and manual entry (decisions #26-#31). Updated overview, architecture §11/§13, checklists and `CLAUDE.md`. Then added the testing rule: unit and integration tests only, no emulator or device testing per feature (#32); device checklists kept and run on real devices before every release (#33). Open: iOS Shortcuts feasibility check; job queue; coverage CI.
- **2026-12-05:** Wrote `GOOGLE_PLAY_COMPLIANCE.md` from Play policy pages checked on 2026-12-05: Fincy applies under the "SMS-based money management" exception with only `READ_SMS` and `RECEIVE_SMS`. Added the related checks to `REVIEW_CHECKLIST.md`, two footshots, and pointers in ARCHITECTURE.md §4 and `CLAUDE.md`. Open: Financial features category; re-check the notification-access policy before building the listener.
- **2026-12-05:** Restructured into a monorepo (`mobile/`, `backend/`, `docs/`). Switched the backend plan from FastAPI to Node + Express 5 + TypeScript and built its scaffold. Moved the decision log to `DECISIONS.md`, added this file, and added session rules to `CLAUDE.md`. Rewrote `PROJECT_OVERVIEW.md` with the owner's product scope: learned categorisation, the shared UPI ID registry, bill splitting, no new steps in the payment journey, investment tracking (planned); decisions #14-#19. Owner answered the follow-ups: registry shows general categories only with top-5 percentages (#20), splits work with non-users who can join later (#21), settle-up via UPI intent or manual record (#22), popups and investment sources deferred (#23), registry threshold of 5 users (#24), non-users identified by phone number pending a legal check (#25). Docs committed and pushed to `main`. Open: the "Next up" order; the DPDP legal check; ARCHITECTURE.md does not yet design splitting or investments.
