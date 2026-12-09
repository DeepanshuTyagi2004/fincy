# Fincy — Operations

Operator tasks run by hand against the backend. Each one is a CLI script, never an HTTP route.

## Give a test account premium (comp grant)

A complimentary (comp) grant gives an account Premium without a store purchase (`DECISIONS.md` #113, `SECURITY.md` §4.6). It is a support action: it is written to `comp_grants` and logged in `entitlement_events` with actor `support`. There is no app switch for Premium, and there must never be one.

**Before you start**

- `backend/.env.keys` is present (it decrypts `backend/.env`).
- PostgreSQL for that env is running (dev: `docker compose up -d` from the repo root).
- The account exists: the person has signed in to the app at least once.

**Grant** (from the repo root):

```sh
# Open-ended, by phone number (E.164)
npm --prefix backend run comp:grant -- --phone +919876543210 --reason "owner test device"

# Until the end of a day in India time, by user id
npm --prefix backend run comp:grant -- --user <user-uuid> --until 2027-03-31 --reason "beta tester"
```

- `--reason` is required (at most 500 characters). `--by <name>` names the operator; it defaults to your OS user name.
- `--until YYYY-MM-DD` lasts through that day in IST. Leave it out for an open-ended grant.
- Granting again adds another grant; the longest running one counts.
- The script applies pending migrations first (as the server does on start), then prints the user id and the new entitlement, for example:

```json
{ "userId": "…", "premium": true, "source": "comp", "expiresAt": "9999-12-31T00:00:00.000Z", "state": "active" }
```

If the account also has a store subscription, `source` shows whichever lasts longer. An open-ended grant shows `expiresAt` as 9999-12-31.

**Revoke** ends every running comp grant of the account at once (a store purchase is not touched):

```sh
npm --prefix backend run comp:revoke -- --phone +919876543210
```

**Exit codes:** 0 done, 1 refused (unknown or deleted account, bad `--until`, nothing to revoke), 2 bad usage.

**On the phone:** the app picks up the change on its next refresh (app start, resume or sign-in). On-phone Premium also needs a build with the real entitlement public key: run or build the app with `mobile/tool/with_env.sh` so `FINCY_ENTITLEMENT_PUBLIC_KEY` comes from `mobile/.env`. A build with the default placeholder key verifies no token and stays Free.

**Production:** the same script against the production env, from a machine with production database access and the production `.env.keys`:

```sh
cd backend && npx dotenvx run -f .env.production -- npx tsx src/cli/comp.ts grant --phone +91… --reason "…"
```
