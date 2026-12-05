# Fincy

## Project context

Read the `docs/` folder before starting work. It holds the project context.

| Doc | Read it when |
|---|---|
| `docs/PROJECT_OVERVIEW.md` | Always first: what Fincy is, scope, principles |
| `docs/ARCHITECTURE.md` | Before any structural, data-flow or tech-stack change |
| `docs/COMMON_FOOTSHOTS.md` | Before touching money, dates, parsing, dedup, privacy or Android background code |
| `docs/REVIEW_CHECKLIST.md` | Before finishing a change or reviewing one |
| `docs/TESTING_CHECKLIST.md` | When writing tests or verifying a change |

Check `docs/` for any other documents relevant to the task before making product or architecture decisions.

## Keep docs up to date

When your work changes something these docs describe, update the relevant doc in the same change:

- **ARCHITECTURE.md:** new modules, folders, dependencies, data flow, platform channels, or schema changes. Move items from "(planned)" to built, and add a row to the decision log for significant decisions (date, decision, reason).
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
