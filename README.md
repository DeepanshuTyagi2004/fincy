# Fincy

Automatic financial intelligence and expense tracking for India.

This monorepo holds the app and the backend:

| Folder | What | Stack |
|---|---|---|
| `mobile/` | Android and iOS app | Flutter, Dart |
| `backend/` | API server | Node, Express 5, TypeScript |
| `docs/` | Project context, architecture, checklists | Markdown |

## Setup

Requires Flutter (Dart SDK ^3.11) and Node 22.11 or later.

```sh
npm run install:all
cp backend/.env.example backend/.env
```

## Run

```sh
npm run mobile      # flutter run, from mobile/
npm run backend     # backend in watch mode on PORT (default 3000)
```

In VS Code: Run and Debug, then "Fincy (debug)", "Fincy (Android emulator)" (start the emulator first) or "Backend (debug)".

## Check

```sh
npm run analyze     # flutter analyze --fatal-infos
npm run typecheck   # backend tsc
npm test            # contract check, flutter test + coverage gate, Gradle unit tests, engine, backend vitest
```

Read `docs/PROJECT_OVERVIEW.md` before starting work, then `docs/STATUS.md` for where the work stands.
