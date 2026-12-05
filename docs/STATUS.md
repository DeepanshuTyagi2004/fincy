# Fincy — Status

The handoff between sessions. Read it at the start of every session. Update it before the session ends.

**Last updated:** 2026-12-06

## Phase

Phase 0 (architecture) was approved on 2026-11-09. The app and backend scaffolds and the engine foundation are built. Platform ingestion and the app UI have not started.

## Built

- `mobile/`: default Flutter scaffold (Android, iOS), package `com.fincy.fincy`.
- `backend/`: Express 5 + TypeScript scaffold: zod env config, `GET /health`, 404 and error handlers, Vitest + Supertest tests. No database.
- `mobile/packages/fincy_engine`: pure-Dart engine foundation (money, IST time, parser for HDFC, SBI, ICICI and Axis, Drift store, event identity, reference reconciliation, `FincyEngine` facade) with a 100% coverage gate.
- `.github/workflows/ci.yml`: engine, mobile and backend checks.
- `docs/`: overview, architecture, decision log, coding rules, security rules (`SECURITY.md`: payments HLD/LLD, premium protection, auth, API, app hardening, DPDP/CERT-In), Google Play compliance, checklists, footshots, this file.
- `docs/design/fincy-theme/`: draft Fincy theme, dark and light: clickable motion prototype (`prototype.html`) with the always-available + chooser and 3-step split sheet (#41-#43), reworked light theme (#44), light Home with the dark Home layout in light colours (#49), Insights dot pies with bold outside rings (#47, #50); motion and surface rules (`MOTION.md`); 10 screens as stills and boards; tokens; Geist font; render script; DOM self-test (`selftest.sh`, 61 checks, headless Chrome).
- `docs/design/INSPIRATION.md`: 24 Dribbble reference shots (12 dark, 12 light) with links and patterns. Images are local only in `docs/design/inspiration/` (git-ignored, third-party copyright).
- Root `package.json` with convenience scripts (`mobile`, `backend`, `analyze`, `typecheck`, `test`).

## In progress

App milestone 1 on branch `feat/app-shell`: design `docs/superpowers/specs/2026-12-06-app-shell-and-sms-history-design.md` (#53-#56). Built so far: shell and nav, shared widgets, live Home and transaction detail (2026-12-06). Next: Android SMS history import and the disclosure screen (the Home "Allow SMS access" action is a coming-soon placeholder until then, marked `// ponytail:` in `home_page.dart`).

## Next up

Candidates taken from the docs. The order is not agreed. Confirm with the owner before starting one.

- Android SMS ingestion (native Kotlin, Pigeon bridge to the engine).
- Classification and categories in the engine.
- App wiring: open the engine in the Flutter app and show the ledger.
- Choose the backend job queue (ARCHITECTURE.md §11). The ORM is MikroORM (`DECISIONS.md` #28).
- iOS ingestion: design iOS ingestion and statement import (ARCHITECTURE.md §13 #16, `IOS_INGESTION.md`). Feasibility is confirmed.
- Add 100% coverage enforcement in CI for the app and the backend (the engine is done, `CODING_RULES.md` §4).
- Design shared expenses and splitting in ARCHITECTURE.md (data model, inference, prompts, sync between users). Not covered by Phase 0.
- Dump Drift schema v1 and add a migration-test baseline before the first user build.
- Resolve the open questions in ARCHITECTURE.md §13 that block engine work, starting with #9 (`BEGIN IMMEDIATE` support in Drift).

## Waiting on owner

Proposals and questions that need an owner decision. Once decided, move the result to `DECISIONS.md` and remove it here.

- **Fincy theme draft** (`docs/design/fincy-theme/`): approve or change the prototype, tokens and `MOTION.md`, and the typeface (Geist is proposed). Direction is decided (#39, #40). Once approved, the tokens go into `UI_RULES.md` and `mobile/lib/app/theme/`.
- **Chooser layout refinement:** the final review moved Split and Add expense inside the chooser card as its bottom row (the spec sketch had them under the card). Keep it or move them back.
- **Before splits ship:** the contacts permission must be covered in `GOOGLE_PLAY_COMPLIANCE.md` and the iOS privacy details (#43); UI_RULES needs an error colour token.
- The order of the "Next up" items.
- **Security open items** (`SECURITY.md` §11): sign-in method; India user choice billing; which features are premium; hosting provider and region.
- **Play Financial features declaration:** which category to select in Play Console. Fincy offers no loans; the candidates are "doesn't provide any financial features", "Other" or "Financial advice" (if the analytics count as advice). See `GOOGLE_PLAY_COMPLIANCE.md` §2.7.
- **Legal check (DPDP Act 2023):** may the backend store the phone number of a person who has not joined Fincy, for splits? If not, people must join first (`DECISIONS.md` #25). Get legal advice before building splits with non-users.
- **Deferred (decide when scheduled, `DECISIONS.md` #23):** on-screen popups over other apps (need `SYSTEM_ALERT_WINDOW`, restricted by Google Play); investment tracking data sources.

## Session log

Newest first. One entry per session: date, what changed, what is left open. Keep about the last 10 entries and delete older ones once git history holds them.

- **2026-12-06 (11):** Owner picked option B from a comparison of Insights pie looks. Decision #50: dot rings outside each circle (two rows, ink, teal when selected), centred cluster, month total in the card header, detail row with change vs Nov. Prototype and self-test updated (61 checks); Insights stills and boards re-rendered, other stills unchanged. Open: owner review.
- **2026-12-06 (12):** Owner set the security rules: payment checks only on the backend (#51) and premium protection as a mix of server-backed premium and hardened on-phone extras (#52). Wrote `docs/SECURITY.md` (threat model, payments HLD/LLD, entitlement tokens, Play Integrity and App Attest, auth, API, MASVS app rules, DPDP and CERT-In, operations) from store and law sources checked on 2026-12-06; added review checklist items and a pointer in `ARCHITECTURE.md` §11. Open: §11 owner items.
- **2026-12-06 (10):** Owner asked for an always-available way to split and a better light mode. Decisions #41-#44 (chooser on +, start from found payments, past people plus contacts, bright glass with an ink hero), #45 (dot matrix stays after comparing capsule bars, Meter, Station board, Mint, Pulli and Paisa) #46 (Insights dot donut), #47 (Insights dot pies sized by share, supersedes #46) and #48 (light Home matches dark Home, superseded by #49: light Home keeps the dark layout in light colours, no dark band). Spec `docs/superpowers/specs/2026-12-05-split-entry-and-light-mode-design.md`, plan `docs/superpowers/plans/2026-12-05-split-entry-and-light-mode.md`, dot donut note `docs/superpowers/specs/2026-12-06-insights-dot-donut-design.md`. Built in the prototype with a self-test (60 checks), reviewed per task and as a whole branch; dark theme unchanged (pixel-checked). Open: owner review of the prototype and the chooser refinement; contacts compliance before splits ship.
- **2026-12-05 (9):** Owner found the static mockups plain and asked for a Nexux-style home, glassmorphism, dot matrix and real transitions (#40). Replaced the mockups with a clickable prototype (`docs/design/fincy-theme/prototype.html`, also published privately as an artifact), wrote `MOTION.md`, re-rendered 8 screens per theme. All flows clicked through in Chrome with no script errors. Open: owner review; haptics and Flutter building blocks for motion.
- **2026-12-05 (8):** Owner picked three references (Nexux, Ayesha, Tino) and a monochrome base with one teal accent (#39). Built Fincy's own theme draft in `docs/design/fincy-theme/`: Home, Insights, Budgets & savings, Split the bill and Categorise a UPI payment, in dark and light, with tokens checked for WCAG AA contrast. Open: owner review of the draft and the typeface (Geist proposed); states and edge-case designs.
- **2026-12-05 (7):** Collected dark and light design references from Dribbble: 24 shots in `docs/design/inspiration/` (git-ignored, the repo is public and the images are third-party) and an index with links and patterns in `docs/design/INSPIRATION.md`. One Dribbble concept (Odama, shot 27277816) is named "Fincy - AI Finance Mobile App". Open: brand colour and typeface; check the Fincy name before the store listing.

- **2026-12-05 (6):** Wrote `UI_RULES.md`: own design system on Material 3 (#35), tokens from day one, shared components, edge cases (safe areas, keyboard, text scale, small screens, states, accessibility) and widget-test coverage (#36). Engine PR opened: https://github.com/DeepanshuTyagi2004/fincy/pull/1. Owner approved both engine storage simplifications (#37, #38). Open: brand colour and typeface.
- **2026-12-05 (5):** Built the engine foundation on `feat/engine-foundation`: money, IST time, parser with 4 banks, Drift store, event identity, reference reconciliation, facade, 100% coverage gate, CI workflow. Two deviations from §9 recorded there (facts as columns, no `v_ledger` yet). Open: CI workflow not yet run on GitHub; notifications, refunds, classification, decisions, sync, app wiring.
- **2026-12-05 (4):** Checked iOS feasibility and wrote `IOS_INGESTION.md`: the Shortcuts Message automation plus an App Intent works (several shipping apps use it); one-tap setup is not possible; no SMS history on iOS; screened senders block it. Added iOS footshots. Owner accepted the 3-step (iOS 27+) and 5-step (iOS 17-26) setup; edge cases go into the iOS ingestion design (#34). Open: which piece to build first.
- **2026-12-05 (3):** Wrote `CODING_RULES.md`: clean simple code with ponytail, every feature on both platforms, PostgreSQL by default with MongoDB only where needed, MikroORM, 100% feature-level coverage without test bloat. Android and iOS now launch together; iOS ingestion is a Shortcuts automation plus statement import and manual entry (decisions #26-#31). Updated overview, architecture §11/§13, checklists and `CLAUDE.md`. Then added the testing rule: unit and integration tests only, no emulator or device testing per feature (#32); device checklists kept and run on real devices before every release (#33). Open: iOS Shortcuts feasibility check; job queue; coverage CI.
- **2026-12-05 (2):** Wrote `GOOGLE_PLAY_COMPLIANCE.md` from Play policy pages checked on 2026-12-05: Fincy applies under the "SMS-based money management" exception with only `READ_SMS` and `RECEIVE_SMS`. Added the related checks to `REVIEW_CHECKLIST.md`, two footshots, and pointers in ARCHITECTURE.md §4 and `CLAUDE.md`. Open: Financial features category; re-check the notification-access policy before building the listener.
- **2026-12-05:** Restructured into a monorepo (`mobile/`, `backend/`, `docs/`). Switched the backend plan from FastAPI to Node + Express 5 + TypeScript and built its scaffold. Moved the decision log to `DECISIONS.md`, added this file, and added session rules to `CLAUDE.md`. Rewrote `PROJECT_OVERVIEW.md` with the owner's product scope: learned categorisation, the shared UPI ID registry, bill splitting, no new steps in the payment journey, investment tracking (planned); decisions #14-#19. Owner answered the follow-ups: registry shows general categories only with top-5 percentages (#20), splits work with non-users who can join later (#21), settle-up via UPI intent or manual record (#22), popups and investment sources deferred (#23), registry threshold of 5 users (#24), non-users identified by phone number pending a legal check (#25). Docs committed and pushed to `main`. Open: the "Next up" order; the DPDP legal check; ARCHITECTURE.md does not yet design splitting or investments.
