# Fincy — Status

The handoff between sessions. Read it at the start of every session. Update it before the session ends.

**Last updated:** 2026-12-05

## Phase

Phase 0 (architecture) was approved on 2026-11-09. The app and backend scaffolds are built. Feature implementation has not started.

## Built

- `mobile/`: default Flutter scaffold (Android, iOS), package `com.fincy.fincy`.
- `backend/`: Express 5 + TypeScript scaffold: zod env config, `GET /health`, 404 and error handlers, Vitest + Supertest tests. No database.
- `docs/`: overview, architecture, decision log, checklists, footshots, this file.
- Root `package.json` with convenience scripts (`mobile`, `backend`, `analyze`, `typecheck`, `test`).

## In progress

Nothing.

## Next up

Candidates taken from the docs. The order is not agreed. Confirm with the owner before starting one.

- Write `docs/GOOGLE_PLAY_COMPLIANCE.md`. ARCHITECTURE.md §4 references it as the SMS-permission release gate, but it does not exist yet.
- Create the `packages/fincy_engine` skeleton with its architecture tests and `--fatal-infos` CI (ARCHITECTURE.md §3).
- Choose the backend ORM, migration tool and job queue (ARCHITECTURE.md §11).
- Design shared expenses and splitting in ARCHITECTURE.md (data model, inference, prompts, sync between users). Not covered by Phase 0.
- Resolve the open questions in ARCHITECTURE.md §13 that block engine work, starting with #1 (SQLCipher) and #9 (`BEGIN IMMEDIATE` support in Drift).

## Waiting on owner

Proposals and questions that need an owner decision. Once decided, move the result to `DECISIONS.md` and remove it here.

- The order of the "Next up" items.
- **Legal check (DPDP Act 2023):** may the backend store the phone number of a person who has not joined Fincy, for splits? If not, people must join first (`DECISIONS.md` #25). Get legal advice before building splits with non-users.
- **Deferred (decide when scheduled, `DECISIONS.md` #23):** on-screen popups over other apps (need `SYSTEM_ALERT_WINDOW`, restricted by Google Play); investment tracking data sources.

## Session log

Newest first. One entry per session: date, what changed, what is left open. Keep about the last 10 entries and delete older ones once git history holds them.

- **2026-12-05:** Restructured into a monorepo (`mobile/`, `backend/`, `docs/`). Switched the backend plan from FastAPI to Node + Express 5 + TypeScript and built its scaffold. Moved the decision log to `DECISIONS.md`, added this file, and added session rules to `CLAUDE.md`. Rewrote `PROJECT_OVERVIEW.md` with the owner's product scope: learned categorisation, the shared UPI ID registry, bill splitting, no new steps in the payment journey, investment tracking (planned); decisions #14-#19. Owner answered the follow-ups: registry shows general categories only with top-5 percentages (#20), splits work with non-users who can join later (#21), settle-up via UPI intent or manual record (#22), popups and investment sources deferred (#23), registry threshold of 5 users (#24), non-users identified by phone number pending a legal check (#25). Docs committed on branch `docs/product-scope-and-session-rules`. Open: the "Next up" order; the DPDP legal check; ARCHITECTURE.md does not yet design splitting or investments.
