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

### Phone without a cable (Cloudflare Tunnel)

```sh
npm run tunnel      # Postgres, backend on 3210 and a Cloudflare quick tunnel; prints the https URL
npm run tunnel:apk  # same, then builds a release APK on that URL and installs it (adb)
```

Needs `cloudflared` (`brew install cloudflared`), Docker and `mobile/.env.keys`. The backend still runs on this machine: keep it awake and the script running. A quick tunnel gets a new `trycloudflare.com` URL on every start, so run `tunnel:apk` again after a restart. For a fixed URL, create a named tunnel in Cloudflare Zero Trust that routes a hostname to `http://localhost:3210`, then set `CLOUDFLARE_TUNNEL_TOKEN` and `FINCY_PUBLIC_URL` before running. The release APK is signed with the debug key for now, so it installs over a debug build and keeps its data.

In VS Code: Run and Debug, then "Fincy (debug)", "Fincy (Android emulator)" (start the emulator first) or "Backend (debug)".

## Check

```sh
npm run analyze     # flutter analyze --fatal-infos
npm run typecheck   # backend tsc
npm test            # contract check, flutter test + coverage gate, Gradle unit tests, engine, backend vitest
```

Read `docs/PROJECT_OVERVIEW.md` before starting work, then `docs/STATUS.md` for where the work stands.
