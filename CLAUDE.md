# Fincy

## Project context

Read the `docs/` folder before starting work. It holds the project context.

| Doc | Read it when |
|---|---|
| `docs/PROJECT_OVERVIEW.md` | Always first: what Fincy is, scope, principles |
| `docs/STATUS.md` | Always, at session start: phase, what is built, in progress, next up, session log |
| `docs/DECISIONS.md` | Before proposing anything that might contradict an earlier decision |
| `docs/CODING_RULES.md` | Always, before writing or reviewing code: clean code, ponytail, both platforms, databases, tests |
| `docs/UI_RULES.md` | Always, before writing or reviewing UI code in `mobile/lib/`: design tokens, components, edge cases |
| `docs/ARCHITECTURE.md` | Before any structural, data-flow or tech-stack change |
| `docs/SECURITY.md` | Before touching payments, premium features, sign-in, the backend API, storage, networking or release builds |
| `docs/GOOGLE_PLAY_COMPLIANCE.md` | Before touching permissions, the manifest, SDKs, the store listing, or anything that uses, shares or uploads SMS-derived data |
| `docs/IOS_INGESTION.md` | Before touching iOS ingestion: Shortcuts automation, App Intent, setup UX |
| `docs/COMMON_FOOTSHOTS.md` | Before touching money, dates, parsing, dedup, privacy or Android background code |
| `docs/REVIEW_CHECKLIST.md` | Before finishing a change or reviewing one |
| `docs/TESTING_CHECKLIST.md` | When writing tests or verifying a change |
| `docs/OPERATIONS.md` | Before an operator task on the backend (for example a comp Premium grant) |

Check `docs/` for any other documents relevant to the task before making product or architecture decisions.

## Session workflow

Each session must be able to start from the repo alone. Chat history and Claude memory are not the source of truth; `docs/` is.

**At session start:**

1. Read `docs/PROJECT_OVERVIEW.md`, `docs/STATUS.md` and the `docs/DECISIONS.md` log.
2. Tell the user in one or two lines where the work stands (from `STATUS.md`) before starting the task.
3. If the task conflicts with an Active decision, say so and ask before going ahead.

**During the session:**

- When the user makes or agrees to a significant decision (see `DECISIONS.md`, "What to record"), add it to `DECISIONS.md` right away, not at the end. Record only decisions the user made or agreed to. Do not log your own proposals as decisions.
- To change an earlier decision, add a new row that supersedes it. Never rewrite an old row.
- Put open questions for the user in `STATUS.md` under "Waiting on owner".

**Before the session ends** (or when a task is finished, or the user says they are stopping):

1. Update `docs/STATUS.md`: "Last updated", "Built", "In progress", "Next up", "Waiting on owner".
2. Add a session log entry at the top: date, what changed, what is left open.
3. If work stopped midway, say in "In progress" exactly where it stopped and the next step, so another session can resume it.

Use absolute dates (YYYY-MM-DD) in all docs, never "today" or "last week".

## Keep docs up to date

When your work changes something these docs describe, update the relevant doc in the same change:

- **ARCHITECTURE.md:** new modules, folders, dependencies, data flow, platform channels, or schema changes. Move items from "(planned)" to built, and keep §2 "Current state" accurate.
- **DECISIONS.md:** every significant decision (see Session workflow).
- **STATUS.md:** at the end of every session and whenever the phase, the in-progress work or the next steps change.
- **COMMON_FOOTSHOTS.md:** when you hit (or narrowly avoid) a non-obvious bug or trap, add it with the fix.
- **REVIEW_CHECKLIST.md / TESTING_CHECKLIST.md:** when a new area needs checking (for example a new ingestion source, new bank template, or new permission).
- **PROJECT_OVERVIEW.md:** only when product scope or principles change, and only with the user's agreement.

Keep edits short and factual. Do not rewrite docs that are unaffected by the change. If code and docs disagree, flag it to the user rather than guessing which is right.

## Repo layout

Monorepo:

- `mobile/`: Flutter app (Android and iOS). Entry point: `mobile/lib/main.dart`. Run Flutter commands from `mobile/`.
- `backend/`: Node backend (Express 5, TypeScript, ESM). Entry point: `backend/src/server.ts`.
- `docs/`: project context (shared).

## Running

- App in VS Code: Run and Debug, then "Fincy (debug)" (`.vscode/launch.json`). CLI: `cd mobile && flutter run`.
- Backend in VS Code: "Backend (debug)". CLI: `npm run backend` from the root (copy `backend/.env.example` to `backend/.env` first).
- Checks from the root: `npm run analyze`, `npm run typecheck`, `npm test`.
- To verify a change, run these checks (unit and integration tests). Do not launch an emulator, simulator, device or the app to test a feature (`docs/CODING_RULES.md` §4).
