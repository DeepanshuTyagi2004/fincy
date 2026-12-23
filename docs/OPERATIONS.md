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

## Store review: let a reviewer buy with sandbox purchases

Apple reviews the app with sandbox purchases, and Google review and license testers use test purchases. Production refuses both, except from the accounts listed in `STORE_REVIEWER_USER_IDS` (`DECISIONS.md` #206, `SECURITY.md` §4.6).

**Before submitting a build for review**

1. Make the review account: sign in to the production app with the sign-in details you will give the reviewer in App Store Connect ("App Review Information") or the Play Console ("App access").
2. Find its user id, in the production database: `select id from users where phone_e164 = '+91…' and deleted_at is null;`
3. Set `STORE_REVIEWER_USER_IDS` in the production environment to that id (several: separate them with commas, nothing else). The server refuses to start on a value that is not a list of ids. Ids are personal data: do not paste them into tickets, chat or logs.
4. Restart the backend. Leave `STORE_ALLOW_SANDBOX` unset; `true` is refused in production.
5. Check that `APPLE_APP_ID` is set and that App Store Connect has the sandbox notification URL set to `/v1/webhooks/apple`.
6. Check that the review account is Free, so the reviewer can see the paywall and buy.

**After the review**

- Clear `STORE_REVIEWER_USER_IDS` and restart. Sandbox access already granted lasts only to the end of its short sandbox period; renewals are refused from then on.
- A reviewer who deletes the review account (Apple often tests deletion) and signs up again gets a new user id: add it.

## Sign a release build (Android)

A release build stops without the release key. The key is made once by the owner and never goes in the repo (`key.properties`, `*.jks` and `*.keystore` are git-ignored).

1. Create the key outside the repo and choose the passwords yourself:

```sh
keytool -genkeypair -v -keystore ~/fincy-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

2. Create `mobile/android/key.properties`:

```properties
storeFile=/absolute/path/to/fincy-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

3. Build: `cd mobile && tool/with_env.sh production build appbundle`.

Keep a backup of the key file and its passwords in a password manager. With Play App Signing a lost upload key can be reset; without it the app can never be updated again. Add the SHA-1 of this key, and of the Play signing key, to Firebase and Google sign-in (`SIGN_IN_SETUP.md`, `GMAIL_SETUP.md`).

`FINCY_DEBUG_SIGNING=1` signs a release build with the debug key instead. `npm run tunnel:apk` sets it, because that APK is only for the connected phone. Never give such a build to testers: a later build with the real key cannot update it, and reinstalling deletes their ledger.
